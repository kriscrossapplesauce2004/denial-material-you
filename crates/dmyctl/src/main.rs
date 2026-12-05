use std::path::Path;

use anyhow::{Context, Result, bail};
use clap::{Parser, Subcommand};
use dmy_color::MaterialYouPalette;
use dmy_daemon::{
    config::{load_or_migrate, save_config_atomic, set_key_atomic},
    ipc::DEFAULT_SEED_ARGB,
    paths::XdgDirs,
    theme::{rollback_targets, sync_all},
};
use dmy_proto::{
    CaptureMode, ColorStyle, ContrastMode, IpcFrame, Request, RequestEnvelope, Response,
    ResponseEnvelope, SyncTarget, TileLayout,
    config::{format_hex_rgb, parse_hex_rgb},
};
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};
use tokio::net::UnixStream;

#[derive(Debug, Parser)]
#[command(
    name = "dmyctl",
    version,
    about = "Control CLI for Denial Material You"
)]
struct Cli {
    /// Emit raw JSON output instead of human-readable text.
    #[arg(long, global = true)]
    json: bool,

    /// Override Unix socket path (defaults to $XDG_RUNTIME_DIR/denial-material-you.sock).
    #[arg(long, global = true)]
    socket: Option<String>,

    #[command(subcommand)]
    command: Commands,
}

#[derive(Debug, Subcommand)]
enum Commands {
    /// Print daemon health, active seed, style, and connected socket clients.
    Status,
    /// Theme, style, seed, Chameleon sync, and rollback commands.
    Theme {
        #[command(subcommand)]
        action: ThemeCmd,
    },
    /// External monitor hardware DDC/CI brightness commands.
    Ddc {
        #[command(subcommand)]
        action: DdcCmd,
    },
    /// Wayland clipboard vault commands.
    Clip {
        #[command(subcommand)]
        action: ClipCmd,
    },
    /// Glass Capture, OCR, and Eyedropper commands.
    Capture {
        #[command(subcommand)]
        action: CaptureCmd,
    },
    /// Hardware PipeWire screen recording commands.
    Record {
        #[command(subcommand)]
        action: RecordCmd,
    },
    /// Auto-tile visible windows on the active workspace.
    Tile {
        /// Optional layout: mosaic | master-stack | columns.
        layout: Option<String>,
    },
    /// Read or write keys in material-you.toml.
    Config {
        #[command(subcommand)]
        action: ConfigCmd,
    },
}

#[derive(Debug, Subcommand)]
enum ThemeCmd {
    /// Switch Material 3 style, contrast, or dark/light mode.
    Set {
        #[arg(long)]
        style: Option<String>,
        #[arg(long)]
        contrast: Option<String>,
        #[arg(long)]
        dark: Option<bool>,
    },
    /// Override seed color (#RRGGBB) or reset to live wallpaper seed.
    Seed {
        /// Hex color like "#D0BCFF".
        hex: Option<String>,
        /// Reset override to live wallpaper seed.
        #[arg(long)]
        wallpaper: bool,
    },
    /// Force re-apply managed Chameleon theme blocks.
    Sync {
        /// Comma-separated target list (e.g. kitty,gtk4).
        #[arg(long)]
        target: Option<String>,
        /// Rewrite files even if content hash matches.
        #[arg(long)]
        force: bool,
    },
    /// Cleanly strip managed blocks and restore backups.
    Rollback {
        #[arg(long)]
        all: bool,
        #[arg(long)]
        target: Option<String>,
    },
}

#[derive(Debug, Subcommand)]
enum DdcCmd {
    /// List detected DDC/CI monitors.
    List,
    /// Set monitor brightness (0..=100).
    Set { output: String, percent: u8 },
}

#[derive(Debug, Subcommand)]
enum ClipCmd {
    /// List recent clipboard items.
    List {
        #[arg(long, default_value_t = 20)]
        limit: u32,
    },
    /// Search clipboard history via FTS5.
    Search {
        query: String,
        #[arg(long, default_value_t = 20)]
        limit: u32,
    },
    /// Clear clipboard history.
    Wipe {
        #[arg(long)]
        include_pinned: bool,
    },
}

#[derive(Debug, Subcommand)]
enum CaptureCmd {
    Region,
    Window,
    Output { output: Option<String> },
    Ocr,
    PickColor,
}

#[derive(Debug, Subcommand)]
enum RecordCmd {
    Toggle {
        /// Audio mix: none | sys | mic | sys+mic
        #[arg(long, default_value = "none")]
        audio: String,
    },
    Status,
}

#[derive(Debug, Subcommand)]
enum ConfigCmd {
    Get { key: String },
    Set { key: String, value: String },
}

#[tokio::main]
async fn main() -> Result<()> {
    let cli = Cli::parse();
    let dirs = XdgDirs::from_env();
    let sock = cli
        .socket
        .as_deref()
        .map(std::path::PathBuf::from)
        .unwrap_or_else(|| dirs.socket_path());

    let output = execute_command(&cli.command, &dirs, &sock, cli.json).await?;
    if !output.is_empty() {
        println!("{output}");
    }
    Ok(())
}

async fn send_request(sock: &Path, request: Request) -> Result<Option<Response>> {
    let stream = match UnixStream::connect(sock).await {
        Ok(s) => s,
        Err(_) => return Ok(None),
    };
    let (reader, mut writer) = stream.into_split();
    let mut lines = BufReader::new(reader).lines();

    let env = RequestEnvelope { id: 1, request };
    let mut bytes = serde_json::to_vec(&env)?;
    bytes.push(b'\n');
    writer.write_all(&bytes).await?;
    writer.flush().await?;

    let Some(line) = lines.next_line().await? else {
        bail!("daemon closed connection unexpectedly");
    };
    let frame: IpcFrame = serde_json::from_str(&line)?;
    match frame {
        IpcFrame::Response(ResponseEnvelope {
            ok: true,
            result: Some(res),
            ..
        }) => Ok(Some(res)),
        IpcFrame::Response(ResponseEnvelope {
            ok: false, error, ..
        }) => bail!("{}", error.unwrap_or_else(|| "daemon error".to_string())),
        _ => bail!("unexpected IPC frame"),
    }
}

fn parse_targets(raw: Option<&str>) -> Result<Vec<SyncTarget>> {
    let Some(s) = raw else {
        return Ok(Vec::new());
    };
    let mut out = Vec::new();
    for part in s.split(',').map(str::trim).filter(|p| !p.is_empty()) {
        let t =
            SyncTarget::parse_str(part).with_context(|| format!("unknown sync target `{part}`"))?;
        if !out.contains(&t) {
            out.push(t);
        }
    }
    Ok(out)
}

async fn execute_command(
    cmd: &Commands,
    dirs: &XdgDirs,
    sock: &Path,
    as_json: bool,
) -> Result<String> {
    match cmd {
        Commands::Status => {
            if let Some(resp) = send_request(sock, Request::Status).await? {
                return format_response(&resp, as_json);
            }
            // Offline TOML fallback.
            let cfg = load_or_migrate(dirs)?;
            if as_json {
                return Ok(serde_json::to_string_pretty(&serde_json::json!({
                    "daemon": "offline",
                    "style": cfg.palette.style,
                    "contrast": cfg.palette.contrast,
                    "dark": cfg.palette.dark,
                    "seed_override": cfg.palette.seed_override,
                    "config_path": dirs.config_file(),
                }))?);
            }
            Ok(format!(
                "dmy-daemon: offline (TOML fallback)\nstyle: {}\ncontrast: {}\ndark: {}\nconfig: {}",
                cfg.palette.style.as_kebab(),
                cfg.palette.contrast.as_str(),
                cfg.palette.dark,
                dirs.config_file().display()
            ))
        }

        Commands::Config { action } => match action {
            ConfigCmd::Get { key } => {
                if let Some(resp) =
                    send_request(sock, Request::GetConfigKey { key: key.clone() }).await?
                {
                    return format_response(&resp, as_json);
                }
                let cfg = load_or_migrate(dirs)?;
                let val = cfg.get_key(key)?;
                if as_json {
                    Ok(serde_json::to_string_pretty(&serde_json::json!({
                        "key": key,
                        "value": val,
                    }))?)
                } else {
                    Ok(format_scalar(&val))
                }
            }
            ConfigCmd::Set { key, value } => {
                if let Some(resp) = send_request(
                    sock,
                    Request::SetConfigKey {
                        key: key.clone(),
                        value: value.clone(),
                    },
                )
                .await?
                {
                    return format_response(&resp, as_json);
                }
                let path = dirs.config_file();
                let (cfg, _) = set_key_atomic(&path, key, value)?;
                let val = cfg.get_key(key)?;
                if as_json {
                    Ok(serde_json::to_string_pretty(&cfg)?)
                } else {
                    Ok(format!("{key} = {} (offline)", format_scalar(&val)))
                }
            }
        },

        Commands::Theme { action } => match action {
            ThemeCmd::Set {
                style,
                contrast,
                dark,
            } => {
                let mut cfg = load_or_migrate(dirs)?;
                let parsed_style = match style {
                    Some(s) => ColorStyle::parse_flexible(s)
                        .with_context(|| format!("unknown style `{s}`"))?,
                    None => cfg.palette.style,
                };
                let parsed_contrast = match contrast {
                    Some(c) => Some(
                        ContrastMode::parse_str(c)
                            .with_context(|| format!("unknown contrast `{c}`"))?,
                    ),
                    None => None,
                };
                if let Some(resp) = send_request(
                    sock,
                    Request::SetStyle {
                        style: parsed_style,
                        contrast: parsed_contrast,
                        dark: *dark,
                    },
                )
                .await?
                {
                    return format_response(&resp, as_json);
                }
                // Offline fallback: update TOML + run Chameleon sync locally.
                cfg.palette.style = parsed_style;
                if let Some(c) = parsed_contrast {
                    cfg.palette.contrast = c;
                }
                if let Some(d) = dark {
                    cfg.palette.dark = *d;
                }
                save_config_atomic(&dirs.config_file(), &cfg)?;
                let seed = parse_hex_rgb(&cfg.palette.seed_override).unwrap_or(DEFAULT_SEED_ARGB);
                let pal = MaterialYouPalette::from_seed(
                    seed,
                    cfg.palette.style,
                    cfg.palette.dark,
                    cfg.palette.contrast,
                );
                let _ = sync_all(&pal, &cfg, dirs, &[], false)?;
                let payload = pal.to_payload();
                format_response(&Response::Palette(payload), as_json)
            }

            ThemeCmd::Seed { hex, wallpaper } => {
                let seed_hex = if *wallpaper {
                    None
                } else {
                    match hex {
                        Some(h) => {
                            let argb = parse_hex_rgb(h)
                                .with_context(|| format!("invalid hex seed `{h}`"))?;
                            Some(format_hex_rgb(argb))
                        }
                        None => bail!("provide a #RRGGBB hex seed or pass --wallpaper"),
                    }
                };
                if let Some(resp) = send_request(
                    sock,
                    Request::SetSeed {
                        seed_hex: seed_hex.clone(),
                    },
                )
                .await?
                {
                    return format_response(&resp, as_json);
                }
                let mut cfg = load_or_migrate(dirs)?;
                cfg.palette.seed_override = seed_hex.unwrap_or_default();
                save_config_atomic(&dirs.config_file(), &cfg)?;
                Ok(format!(
                    "seed_override = {} (offline)",
                    if cfg.palette.seed_override.is_empty() {
                        "<wallpaper>"
                    } else {
                        &cfg.palette.seed_override
                    }
                ))
            }

            ThemeCmd::Sync { target, force } => {
                let targets = parse_targets(target.as_deref())?;
                if let Some(resp) = send_request(
                    sock,
                    Request::SyncTheme {
                        targets: targets.clone(),
                        force: *force,
                    },
                )
                .await?
                {
                    return format_response(&resp, as_json);
                }
                let cfg = load_or_migrate(dirs)?;
                let seed = parse_hex_rgb(&cfg.palette.seed_override).unwrap_or(DEFAULT_SEED_ARGB);
                let pal = MaterialYouPalette::from_seed(
                    seed,
                    cfg.palette.style,
                    cfg.palette.dark,
                    cfg.palette.contrast,
                );
                let out = sync_all(&pal, &cfg, dirs, &targets, *force)?;
                format_response(
                    &Response::SyncReport {
                        applied: out.applied,
                        skipped: out.skipped,
                        errors: out.errors,
                        elapsed_ms: out.elapsed_ms,
                    },
                    as_json,
                )
            }

            ThemeCmd::Rollback { all: _, target } => {
                let targets = parse_targets(target.as_deref())?;
                if let Some(resp) = send_request(
                    sock,
                    Request::RollbackTheme {
                        targets: targets.clone(),
                    },
                )
                .await?
                {
                    return format_response(&resp, as_json);
                }
                let out = rollback_targets(dirs, &targets)?;
                format_response(
                    &Response::RollbackReport {
                        restored: out.restored,
                        errors: out.errors,
                    },
                    as_json,
                )
            }
        },

        Commands::Ddc { action } => {
            let req = match action {
                DdcCmd::List => Request::ListDdcOutputs,
                DdcCmd::Set { output, percent } => Request::SetDdcBrightness {
                    output: output.clone(),
                    percent: (*percent).min(100),
                },
            };
            let resp = send_request(sock, req)
                .await?
                .context("dmy-daemon is not running (required for DDC/CI)")?;
            format_response(&resp, as_json)
        }

        Commands::Clip { action } => {
            let req = match action {
                ClipCmd::List { limit } => Request::ListClips {
                    limit: *limit,
                    offset: 0,
                },
                ClipCmd::Search { query, limit } => Request::SearchClips {
                    query: query.clone(),
                    limit: *limit,
                },
                ClipCmd::Wipe { include_pinned } => Request::WipeClips {
                    include_pinned: *include_pinned,
                },
            };
            let resp = send_request(sock, req)
                .await?
                .context("dmy-daemon is not running (required for clipboard vault)")?;
            format_response(&resp, as_json)
        }

        Commands::Capture { action } => {
            let req = match action {
                CaptureCmd::Region => Request::CaptureFrame {
                    mode: CaptureMode::Region,
                    output: None,
                },
                CaptureCmd::Window => Request::CaptureFrame {
                    mode: CaptureMode::Window,
                    output: None,
                },
                CaptureCmd::Output { output } => Request::CaptureFrame {
                    mode: CaptureMode::Output,
                    output: output.clone(),
                },
                CaptureCmd::Ocr => Request::CaptureFrame {
                    mode: CaptureMode::Ocr,
                    output: None,
                },
                CaptureCmd::PickColor => Request::PickColor { x: None, y: None },
            };
            let resp = send_request(sock, req)
                .await?
                .context("dmy-daemon is not running (required for capture)")?;
            format_response(&resp, as_json)
        }

        Commands::Record { action } => {
            let req = match action {
                RecordCmd::Toggle { audio } => {
                    let lower = audio.to_ascii_lowercase();
                    Request::ToggleRecord {
                        audio_sys: lower.contains("sys"),
                        audio_mic: lower.contains("mic"),
                        output: None,
                        region: None,
                    }
                }
                RecordCmd::Status => Request::RecordStatus,
            };
            let resp = send_request(sock, req)
                .await?
                .context("dmy-daemon is not running (required for screen recording)")?;
            format_response(&resp, as_json)
        }

        Commands::Tile { layout } => {
            let parsed = match layout {
                Some(l) => Some(
                    TileLayout::parse_flexible(l)
                        .with_context(|| format!("unknown tile layout `{l}`"))?,
                ),
                None => None,
            };
            let resp = send_request(sock, Request::TriggerTile { layout: parsed })
                .await?
                .context("dmy-daemon is not running (required to trigger tiling)")?;
            format_response(&resp, as_json)
        }
    }
}

fn format_response(resp: &Response, as_json: bool) -> Result<String> {
    if as_json {
        return Ok(serde_json::to_string_pretty(resp)?);
    }
    match resp {
        Response::Pong { protocol_version } => Ok(format!("pong (v{protocol_version})")),
        Response::Ack => Ok("ok".to_string()),
        Response::Status(s) => Ok(format!(
            "dmy-daemon v{} (protocol v{}, uptime {}s)\nseed: {} · style: {} · contrast: {} · dark: {}\nclients: {}\nconfig: {}\nsocket: {}",
            s.version,
            s.protocol_version,
            s.uptime_secs,
            s.active_seed,
            s.style.as_kebab(),
            s.contrast.as_str(),
            s.dark,
            s.connected_clients,
            s.config_path,
            s.socket_path,
        )),
        Response::ConfigValue { value, .. } => Ok(format_scalar(value)),
        Response::Config(cfg) => Ok(cfg.to_default_toml()),
        Response::Palette(p) => Ok(format!(
            "palette: seed={} style={} contrast={} dark={} primary={}",
            p.seed_hex,
            p.style.as_kebab(),
            p.contrast.as_str(),
            p.dark,
            p.roles.get("primary").map(String::as_str).unwrap_or("-")
        )),
        Response::SyncReport {
            applied,
            skipped,
            errors,
            elapsed_ms,
        } => Ok(format!(
            "synced in {}ms: {} applied, {} skipped, {} errors",
            elapsed_ms,
            applied.len(),
            skipped.len(),
            errors.len()
        )),
        Response::RollbackReport { restored, errors } => Ok(format!(
            "rollback: {} restored, {} errors",
            restored.len(),
            errors.len()
        )),
        _ => Ok(serde_json::to_string_pretty(resp)?),
    }
}

fn format_scalar(v: &serde_json::Value) -> String {
    match v {
        serde_json::Value::String(s) => s.clone(),
        other => other.to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use tempfile::TempDir;

    #[tokio::test]
    async fn offline_config_and_theme_sync_work_without_daemon() {
        let tmp = TempDir::new().unwrap();
        let dirs = XdgDirs::from_root(tmp.path());
        let missing_sock = dirs.socket_path();

        let status = execute_command(&Commands::Status, &dirs, &missing_sock, false)
            .await
            .unwrap();
        assert!(status.contains("offline"));

        let set_out = execute_command(
            &Commands::Config {
                action: ConfigCmd::Set {
                    key: "palette.style".to_string(),
                    value: "expressive".to_string(),
                },
            },
            &dirs,
            &missing_sock,
            false,
        )
        .await
        .unwrap();
        assert!(set_out.contains("expressive"));

        let get_out = execute_command(
            &Commands::Config {
                action: ConfigCmd::Get {
                    key: "palette.style".to_string(),
                },
            },
            &dirs,
            &missing_sock,
            false,
        )
        .await
        .unwrap();
        assert_eq!(get_out, "expressive");

        let sync_out = execute_command(
            &Commands::Theme {
                action: ThemeCmd::Sync {
                    target: Some("kitty,gtk4".to_string()),
                    force: false,
                },
            },
            &dirs,
            &missing_sock,
            false,
        )
        .await
        .unwrap();
        assert!(sync_out.contains("2 applied"));
    }
}
