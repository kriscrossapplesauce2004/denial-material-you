use std::fs;
use std::path::Path;
use std::sync::Arc;
use std::sync::atomic::{AtomicU32, AtomicU64, Ordering};
use std::time::Instant;

use anyhow::{Context, Result};
use dmy_color::MaterialYouPalette;
use dmy_proto::{
    DaemonEvent, DaemonStatus, IpcFrame, MaterialYouConfig, Request, RequestEnvelope, Response,
    ResponseEnvelope, ShmAttachment, ShmKind,
    config::{format_hex_rgb, parse_hex_rgb},
    ipc::IPC_PROTOCOL_VERSION,
};
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};
use tokio::net::{UnixListener, UnixStream};
use tokio::sync::{RwLock, broadcast};
use tracing::{debug, warn};

use crate::config::{load_or_migrate, save_config_atomic, set_key_atomic, watch_config};
use crate::paths::XdgDirs;
use crate::theme::{rollback_targets, sync_all};

/// Default Trails wallpaper accent seed (`#8F7FD8`).
pub const DEFAULT_SEED_ARGB: u32 = 0xFF8F_7FD8;

static SHM_SEQ: AtomicU64 = AtomicU64::new(0);

/// Shared daemon state accessed by Unix socket handlers, config watcher, and
/// Milestone 2 background service engines.
pub struct DaemonState {
    pub dirs: XdgDirs,
    pub started_at: Instant,
    pub config: RwLock<MaterialYouConfig>,
    pub wallpaper_seed: RwLock<u32>,
    pub events_tx: broadcast::Sender<DaemonEvent>,
    pub connected_clients: AtomicU32,
}

impl DaemonState {
    pub fn new(dirs: XdgDirs) -> Result<Arc<Self>> {
        let cfg = load_or_migrate(&dirs)?;
        let (events_tx, _) = broadcast::channel(256);
        Ok(Arc::new(Self {
            dirs,
            started_at: Instant::now(),
            config: RwLock::new(cfg),
            wallpaper_seed: RwLock::new(DEFAULT_SEED_ARGB),
            events_tx,
            connected_clients: AtomicU32::new(0),
        }))
    }

    pub async fn active_seed_argb(&self) -> u32 {
        let cfg = self.config.read().await;
        if !cfg.palette.seed_override.is_empty()
            && let Some(argb) = parse_hex_rgb(&cfg.palette.seed_override)
        {
            return argb;
        }
        *self.wallpaper_seed.read().await
    }

    pub async fn compute_palette(&self) -> MaterialYouPalette {
        let cfg = self.config.read().await.clone();
        let seed = if !cfg.palette.seed_override.is_empty() {
            parse_hex_rgb(&cfg.palette.seed_override).unwrap_or(*self.wallpaper_seed.read().await)
        } else {
            *self.wallpaper_seed.read().await
        };
        MaterialYouPalette::from_seed(
            seed,
            cfg.palette.style,
            cfg.palette.dark,
            cfg.palette.contrast,
        )
    }

    pub fn broadcast(&self, event: DaemonEvent) {
        let _ = self.events_tx.send(event);
    }

    /// Writes a binary payload to `$XDG_RUNTIME_DIR/dmy-shm/` and returns an
    /// out-of-band [`ShmAttachment`] descriptor (zero base64 over JSON!).
    pub fn write_shm_blob(
        &self,
        prefix: &str,
        bytes: &[u8],
        mime_type: &str,
        dims: Option<(u32, u32, u32)>,
    ) -> Result<ShmAttachment> {
        let shm_dir = self.dirs.shm_dir();
        fs::create_dir_all(&shm_dir)?;
        let seq = SHM_SEQ.fetch_add(1, Ordering::Relaxed);
        let filename = format!("{prefix}-{}-{seq}.bin", std::process::id());
        let path = shm_dir.join(filename);
        fs::write(&path, bytes)?;
        Ok(ShmAttachment {
            kind: ShmKind::ShmPath,
            path: Some(path.to_string_lossy().into_owned()),
            fd_index: None,
            byte_len: bytes.len() as u64,
            mime_type: mime_type.to_string(),
            width: dims.map(|d| d.0),
            height: dims.map(|d| d.1),
            stride: dims.map(|d| d.2),
        })
    }

    pub async fn handle_request(&self, req: Request) -> Result<Response> {
        match req {
            Request::Ping => Ok(Response::Pong {
                protocol_version: IPC_PROTOCOL_VERSION,
            }),
            Request::Status => {
                let cfg = self.config.read().await.clone();
                let seed = self.active_seed_argb().await;
                Ok(Response::Status(DaemonStatus {
                    version: env!("CARGO_PKG_VERSION").to_string(),
                    protocol_version: IPC_PROTOCOL_VERSION,
                    uptime_secs: self.started_at.elapsed().as_secs(),
                    active_seed: format_hex_rgb(seed),
                    style: cfg.palette.style,
                    contrast: cfg.palette.contrast,
                    dark: cfg.palette.dark,
                    connected_clients: self.connected_clients.load(Ordering::Relaxed),
                    config_path: self.dirs.config_file().to_string_lossy().into_owned(),
                    socket_path: self.dirs.socket_path().to_string_lossy().into_owned(),
                }))
            }
            Request::Subscribe { .. } => Ok(Response::Ack),

            // --- Config ---
            Request::GetConfig => Ok(Response::Config(self.config.read().await.clone())),
            Request::GetConfigKey { key } => {
                let cfg = self.config.read().await;
                let value = cfg.get_key(&key)?;
                Ok(Response::ConfigValue { key, value })
            }
            Request::SetConfigKey { key, value } => {
                let path = self.dirs.config_file();
                let (next_cfg, diff) = set_key_atomic(&path, &key, &value)?;
                *self.config.write().await = next_cfg.clone();
                if !diff.is_empty() {
                    self.broadcast(DaemonEvent::ConfigChanged {
                        config: next_cfg.clone(),
                        changed_keys: diff.clone(),
                    });
                    if diff
                        .iter()
                        .any(|k| k.starts_with("palette.") || k.starts_with("sync."))
                    {
                        self.emit_palette_and_sync(&next_cfg, false).await;
                    }
                }
                Ok(Response::Config(next_cfg))
            }
            Request::UpdateConfig { config } => {
                let path = self.dirs.config_file();
                let diff = save_config_atomic(&path, &config)?;
                *self.config.write().await = config.clone();
                if !diff.is_empty() {
                    self.broadcast(DaemonEvent::ConfigChanged {
                        config: config.clone(),
                        changed_keys: diff.clone(),
                    });
                    if diff
                        .iter()
                        .any(|k| k.starts_with("palette.") || k.starts_with("sync."))
                    {
                        self.emit_palette_and_sync(&config, false).await;
                    }
                }
                Ok(Response::Config(config))
            }
            Request::ReloadConfig => {
                let next = load_or_migrate(&self.dirs)?;
                let prev = self.config.read().await.clone();
                let diff = crate::config::diff_config_keys(&prev, &next);
                *self.config.write().await = next.clone();
                if !diff.is_empty() {
                    self.broadcast(DaemonEvent::ConfigChanged {
                        config: next.clone(),
                        changed_keys: diff,
                    });
                    self.emit_palette_and_sync(&next, false).await;
                }
                Ok(Response::Config(next))
            }

            // --- Theme / Palette / Chameleon Sync ---
            Request::GetPalette => Ok(Response::Palette(self.compute_palette().await.to_payload())),
            Request::SetStyle {
                style,
                contrast,
                dark,
            } => {
                let mut next = self.config.read().await.clone();
                next.palette.style = style;
                if let Some(c) = contrast {
                    next.palette.contrast = c;
                }
                if let Some(d) = dark {
                    next.palette.dark = d;
                }
                let diff = save_config_atomic(&self.dirs.config_file(), &next)?;
                *self.config.write().await = next.clone();
                if !diff.is_empty() {
                    self.broadcast(DaemonEvent::ConfigChanged {
                        config: next.clone(),
                        changed_keys: diff,
                    });
                }
                let payload = self.emit_palette_and_sync(&next, false).await;
                Ok(Response::Palette(payload))
            }
            Request::SetSeed { seed_hex } => {
                let mut next = self.config.read().await.clone();
                match seed_hex {
                    Some(raw) if !raw.trim().is_empty() => {
                        let argb = parse_hex_rgb(&raw)
                            .with_context(|| format!("invalid hex seed `{raw}`"))?;
                        next.palette.seed_override = format_hex_rgb(argb);
                    }
                    _ => {
                        next.palette.seed_override.clear();
                    }
                }
                let diff = save_config_atomic(&self.dirs.config_file(), &next)?;
                *self.config.write().await = next.clone();
                if !diff.is_empty() {
                    self.broadcast(DaemonEvent::ConfigChanged {
                        config: next.clone(),
                        changed_keys: diff,
                    });
                }
                let payload = self.emit_palette_and_sync(&next, false).await;
                Ok(Response::Palette(payload))
            }
            Request::NotifyWallpaperSeed { seed_hex, .. } => {
                let argb = parse_hex_rgb(&seed_hex)
                    .with_context(|| format!("invalid wallpaper seed `{seed_hex}`"))?;
                *self.wallpaper_seed.write().await = argb;
                let cfg = self.config.read().await.clone();
                let payload = self.emit_palette_and_sync(&cfg, false).await;
                Ok(Response::Palette(payload))
            }
            Request::SyncTheme { targets, force } => {
                let cfg = self.config.read().await.clone();
                let palette = self.compute_palette().await;
                let outcome = sync_all(&palette, &cfg, &self.dirs, &targets, force)?;
                self.broadcast(DaemonEvent::ThemeSynced {
                    applied: outcome.applied.clone(),
                    skipped: outcome.skipped.clone(),
                    elapsed_ms: outcome.elapsed_ms,
                });
                Ok(Response::SyncReport {
                    applied: outcome.applied,
                    skipped: outcome.skipped,
                    errors: outcome.errors,
                    elapsed_ms: outcome.elapsed_ms,
                })
            }
            Request::RollbackTheme { targets } => {
                let outcome = rollback_targets(&self.dirs, &targets)?;
                Ok(Response::RollbackReport {
                    restored: outcome.restored,
                    errors: outcome.errors,
                })
            }

            // --- Tile trigger ---
            Request::TriggerTile { layout } => {
                let resolved = match layout {
                    Some(l) => l,
                    None => self.config.read().await.windowing.default_tile_layout,
                };
                self.broadcast(DaemonEvent::TileRequested { layout: resolved });
                Ok(Response::Ack)
            }

            // --- Capture request broadcast ---
            Request::CaptureFrame { mode, .. } => {
                self.broadcast(DaemonEvent::CaptureRequested { mode });
                anyhow::bail!("capture backend pending Milestone 2")
            }

            // --- Milestone 2 service endpoints (graceful empty defaults in M1) ---
            Request::GetAppMenu { .. } => Ok(Response::AppMenu(None)),
            Request::ActivateAppMenuItem { .. } => Ok(Response::Ack),
            Request::GetLauncherSignals => Ok(Response::LauncherSignals(Vec::new())),
            Request::ListDdcOutputs => Ok(Response::DdcOutputs(Vec::new())),
            Request::SetDdcBrightness { output, percent } => {
                self.broadcast(DaemonEvent::DdcBrightnessChanged {
                    output,
                    percent: percent.min(100),
                });
                Ok(Response::Ack)
            }
            Request::ListClips { .. } | Request::SearchClips { .. } => {
                Ok(Response::Clips(Vec::new()))
            }
            Request::GetClipBlob { .. } => Ok(Response::ClipBlob(None)),
            Request::PinClip { .. }
            | Request::DeleteClip { .. }
            | Request::WipeClips { .. }
            | Request::SelectClip { .. } => Ok(Response::Ack),
            Request::SearchFiles { .. } => Ok(Response::Files(Vec::new())),
            Request::FileIndexStatus => Ok(Response::FileIndexStatus {
                indexed_paths: 0,
                indexing: false,
            }),
            Request::EvalCalc { .. } => Ok(Response::Calc(None)),
            Request::RunOcr { .. } => anyhow::bail!("OCR backend pending Milestone 2"),
            Request::PickColor { .. } => anyhow::bail!("eyedropper backend pending Milestone 2"),
            Request::ToggleRecord { .. } | Request::RecordStatus => {
                Ok(Response::Record(dmy_proto::RecordState {
                    active: false,
                    elapsed_secs: 0,
                    audio_sys: false,
                    audio_mic: false,
                    output_path: None,
                }))
            }
            Request::GetAgenda { .. } => Ok(Response::Agenda(Vec::new())),
            Request::GetSysPulse => Ok(Response::SysPulse(dmy_proto::SysPulseSnapshot {
                cpu_percent: 0.0,
                gpu_percent: None,
                ram_used_bytes: 0,
                ram_total_bytes: 0,
                nvme_busy_percent: None,
                sampled_at_epoch_ms: 0,
            })),
            Request::GetDepthMatte { wallpaper_path } => {
                Ok(Response::DepthMatte(dmy_proto::DepthMatteResult {
                    wallpaper_path,
                    has_subject: false,
                    matte: None,
                }))
            }
        }
    }

    async fn emit_palette_and_sync(
        &self,
        cfg: &MaterialYouConfig,
        force: bool,
    ) -> dmy_proto::PalettePayload {
        let palette = self.compute_palette().await;
        let payload = palette.to_payload();
        self.broadcast(DaemonEvent::PaletteChanged(payload.clone()));
        if cfg.sync.enabled {
            match sync_all(&palette, cfg, &self.dirs, &[], force) {
                Ok(outcome) => {
                    self.broadcast(DaemonEvent::ThemeSynced {
                        applied: outcome.applied,
                        skipped: outcome.skipped,
                        elapsed_ms: outcome.elapsed_ms,
                    });
                }
                Err(err) => {
                    warn!("chameleon theme sync failed: {err:#}");
                }
            }
        }
        payload
    }
}

/// Runs the Unix socket server + `inotify` config hot-reloader until
/// `shutdown` resolves.
pub async fn run_server(
    state: Arc<DaemonState>,
    shutdown: impl std::future::Future<Output = ()>,
) -> Result<()> {
    let sock_path = state.dirs.socket_path();
    bind_and_serve(state, &sock_path, shutdown).await
}

pub async fn bind_and_serve(
    state: Arc<DaemonState>,
    sock_path: &Path,
    shutdown: impl std::future::Future<Output = ()>,
) -> Result<()> {
    if let Some(parent) = sock_path.parent() {
        fs::create_dir_all(parent)?;
    }
    if sock_path.exists() {
        let _ = fs::remove_file(sock_path);
    }

    let listener = UnixListener::bind(sock_path)
        .with_context(|| format!("failed binding unix socket {}", sock_path.display()))?;

    // Start inotify config watcher in background.
    let watcher_handle = match watch_config(state.dirs.config_file()) {
        Ok((watcher, mut rx)) => {
            let st = Arc::clone(&state);
            tokio::spawn(async move {
                let _keep_watcher_alive = watcher;
                while rx.recv().await.is_some() {
                    if let Ok(next) = crate::config::load_from_path(&st.dirs.config_file()) {
                        let prev = st.config.read().await.clone();
                        let diff = crate::config::diff_config_keys(&prev, &next);
                        if !diff.is_empty() {
                            *st.config.write().await = next.clone();
                            st.broadcast(DaemonEvent::ConfigChanged {
                                config: next.clone(),
                                changed_keys: diff.clone(),
                            });
                            if diff
                                .iter()
                                .any(|k| k.starts_with("palette.") || k.starts_with("sync."))
                            {
                                st.emit_palette_and_sync(&next, false).await;
                            }
                        }
                    }
                }
            });
            true
        }
        Err(err) => {
            warn!("failed to watch config file: {err:#}");
            false
        }
    };
    let _ = watcher_handle;

    tokio::pin!(shutdown);
    loop {
        tokio::select! {
            _ = &mut shutdown => {
                break;
            }
            accept_res = listener.accept() => {
                match accept_res {
                    Ok((stream, _addr)) => {
                        let st = Arc::clone(&state);
                        tokio::spawn(async move {
                            if let Err(err) = handle_client(st, stream).await {
                                debug!("client disconnected: {err:#}");
                            }
                        });
                    }
                    Err(err) => {
                        warn!("unix socket accept error: {err:#}");
                    }
                }
            }
        }
    }

    let _ = fs::remove_file(sock_path);
    Ok(())
}

async fn handle_client(state: Arc<DaemonState>, stream: UnixStream) -> Result<()> {
    state.connected_clients.fetch_add(1, Ordering::Relaxed);
    let _guard = ClientCountGuard(&state.connected_clients);

    let (reader, mut writer) = stream.into_split();
    let mut lines = BufReader::new(reader).lines();
    let mut events_rx = state.events_tx.subscribe();
    let mut subscribed_topics: Option<Vec<String>> = None;

    loop {
        tokio::select! {
            line_res = lines.next_line() => {
                let Some(line) = line_res? else {
                    break;
                };
                if line.trim().is_empty() {
                    continue;
                }
                let envelope: RequestEnvelope = match serde_json::from_str(&line) {
                    Ok(env) => env,
                    Err(err) => {
                        let frame = IpcFrame::Response(ResponseEnvelope::err(0, format!("invalid request JSON: {err}")));
                        write_frame(&mut writer, &frame).await?;
                        continue;
                    }
                };
                if let Request::Subscribe { ref topics } = envelope.request {
                    subscribed_topics = Some(topics.clone());
                }
                let resp = match state.handle_request(envelope.request).await {
                    Ok(res) => ResponseEnvelope::ok(envelope.id, res),
                    Err(err) => ResponseEnvelope::err(envelope.id, format!("{err:#}")),
                };
                write_frame(&mut writer, &IpcFrame::Response(resp)).await?;
            }
            ev_res = events_rx.recv(), if subscribed_topics.is_some() => {
                match ev_res {
                    Ok(event) => {
                        if let Some(ref topics) = subscribed_topics
                            && (topics.is_empty() || topics.iter().any(|t| t == event_topic(&event)))
                        {
                            write_frame(&mut writer, &IpcFrame::Event { event }).await?;
                        }
                    }
                    Err(broadcast::error::RecvError::Lagged(_)) => {}
                    Err(broadcast::error::RecvError::Closed) => break,
                }
            }
        }
    }
    Ok(())
}

async fn write_frame<W: AsyncWriteExt + Unpin>(writer: &mut W, frame: &IpcFrame) -> Result<()> {
    let mut bytes = serde_json::to_vec(frame)?;
    bytes.push(b'\n');
    writer.write_all(&bytes).await?;
    writer.flush().await?;
    Ok(())
}

fn event_topic(ev: &DaemonEvent) -> &'static str {
    match ev {
        DaemonEvent::ConfigChanged { .. } => "config_changed",
        DaemonEvent::PaletteChanged(_) => "palette_changed",
        DaemonEvent::ThemeSynced { .. } => "theme_synced",
        DaemonEvent::AppMenuChanged { .. } => "app_menu_changed",
        DaemonEvent::LauncherSignalChanged(_) => "launcher_signal_changed",
        DaemonEvent::DdcBrightnessChanged { .. } => "ddc_brightness_changed",
        DaemonEvent::ClipboardChanged { .. } => "clipboard_changed",
        DaemonEvent::CaptureRequested { .. } => "capture_requested",
        DaemonEvent::RecordStateChanged(_) => "record_state_changed",
        DaemonEvent::AgendaChanged { .. } => "agenda_changed",
        DaemonEvent::SysPulseTick(_) => "sys_pulse_tick",
        DaemonEvent::DepthMatteReady(_) => "depth_matte_ready",
        DaemonEvent::TileRequested { .. } => "tile_requested",
    }
}

struct ClientCountGuard<'a>(&'a AtomicU32);
impl Drop for ClientCountGuard<'_> {
    fn drop(&mut self) {
        self.0.fetch_sub(1, Ordering::Relaxed);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use dmy_proto::ColorStyle;
    use tempfile::TempDir;
    use tokio::sync::oneshot;

    #[tokio::test]
    async fn unix_socket_request_response_and_event_broadcast() {
        let tmp = TempDir::new().unwrap();
        let dirs = XdgDirs::from_root(tmp.path());
        let sock_path = dirs.socket_path();
        let state = DaemonState::new(dirs).unwrap();

        let (tx, rx) = oneshot::channel::<()>();
        let server = tokio::spawn({
            let st = Arc::clone(&state);
            async move {
                run_server(st, async {
                    let _ = rx.await;
                })
                .await
                .unwrap();
            }
        });

        // Wait briefly for socket bind.
        for _ in 0..50 {
            if sock_path.exists() {
                break;
            }
            tokio::time::sleep(std::time::Duration::from_millis(10)).await;
        }

        let stream = UnixStream::connect(&sock_path).await.unwrap();
        let (r, mut w) = stream.into_split();
        let mut lines = BufReader::new(r).lines();

        // 1. Subscribe to events
        let sub = serde_json::to_string(&RequestEnvelope {
            id: 1,
            request: Request::Subscribe { topics: vec![] },
        })
        .unwrap();
        w.write_all(format!("{sub}\n").as_bytes()).await.unwrap();
        let sub_resp: IpcFrame =
            serde_json::from_str(&lines.next_line().await.unwrap().unwrap()).unwrap();
        assert!(matches!(
            sub_resp,
            IpcFrame::Response(ResponseEnvelope {
                id: 1,
                ok: true,
                ..
            })
        ));

        // 2. Set style -> receives PaletteChanged event + Response
        let set_style = serde_json::to_string(&RequestEnvelope {
            id: 2,
            request: Request::SetStyle {
                style: ColorStyle::Vibrant,
                contrast: None,
                dark: None,
            },
        })
        .unwrap();
        w.write_all(format!("{set_style}\n").as_bytes())
            .await
            .unwrap();

        let mut saw_response = false;
        let mut saw_palette_event = false;
        for _ in 0..5 {
            let line = tokio::time::timeout(std::time::Duration::from_secs(2), lines.next_line())
                .await
                .unwrap()
                .unwrap()
                .unwrap();
            let frame: IpcFrame = serde_json::from_str(&line).unwrap();
            match frame {
                IpcFrame::Response(ResponseEnvelope {
                    id: 2, ok: true, ..
                }) => saw_response = true,
                IpcFrame::Event {
                    event: DaemonEvent::PaletteChanged(p),
                } => {
                    assert_eq!(p.style, ColorStyle::Vibrant);
                    saw_palette_event = true;
                }
                _ => {}
            }
            if saw_response && saw_palette_event {
                break;
            }
        }
        assert!(saw_response);
        assert!(saw_palette_event);

        let _ = tx.send(());
        let _ = server.await;
    }
}
