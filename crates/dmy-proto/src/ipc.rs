use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use crate::config::{ColorStyle, ContrastMode, MaterialYouConfig, SyncTarget, TileLayout};

/// Protocol version spoken over `$XDG_RUNTIME_DIR/denial-material-you.sock`.
pub const IPC_PROTOCOL_VERSION: u32 = 1;

/// Default socket filename inside `$XDG_RUNTIME_DIR`.
pub const DEFAULT_SOCKET_NAME: &str = "denial-material-you.sock";

/// Default shared-memory attachment directory inside `$XDG_RUNTIME_DIR`.
pub const DEFAULT_SHM_DIR_NAME: &str = "dmy-shm";

/// Envelope for a client-to-daemon NDJSON frame.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct RequestEnvelope {
    pub id: u64,
    #[serde(flatten)]
    pub request: Request,
}

/// Envelope for a daemon-to-client NDJSON frame (either a response to a
/// request `id`, or an unsolicited broadcast `event`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(tag = "frame", rename_all = "snake_case")]
pub enum IpcFrame {
    Response(ResponseEnvelope),
    Event { event: DaemonEvent },
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ResponseEnvelope {
    pub id: u64,
    pub ok: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub result: Option<Response>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error: Option<String>,
}

impl ResponseEnvelope {
    pub fn ok(id: u64, result: Response) -> Self {
        Self {
            id,
            ok: true,
            result: Some(result),
            error: None,
        }
    }

    pub fn err(id: u64, message: impl Into<String>) -> Self {
        Self {
            id,
            ok: false,
            result: None,
            error: Some(message.into()),
        }
    }
}

/// Out-of-band binary blob descriptor passed over JSON instead of base64.
/// Points either to a file inside `$XDG_RUNTIME_DIR/dmy-shm/` or an `SCM_RIGHTS`
/// `memfd` index.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ShmAttachment {
    pub kind: ShmKind,
    /// Path inside `$XDG_RUNTIME_DIR/dmy-shm/` when `kind == ShmPath`.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub path: Option<String>,
    /// File descriptor index in the accompanying `SCM_RIGHTS` control message
    /// when `kind == Memfd`.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub fd_index: Option<u32>,
    pub byte_len: u64,
    pub mime_type: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub width: Option<u32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub height: Option<u32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub stride: Option<u32>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ShmKind {
    ShmPath,
    Memfd,
}

/// Complete typed request surface across all `dmy-daemon` domains.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(tag = "method", content = "params", rename_all = "snake_case")]
pub enum Request {
    // --- Health & Subscriptions ---
    Ping,
    Status,
    Subscribe {
        /// Empty means subscribe to all event domains.
        #[serde(default)]
        topics: Vec<String>,
    },

    // --- Config ---
    GetConfig,
    GetConfigKey {
        key: String,
    },
    SetConfigKey {
        key: String,
        value: String,
    },
    UpdateConfig {
        config: MaterialYouConfig,
    },
    ReloadConfig,

    // --- Theme / Palette / Chameleon Sync ---
    GetPalette,
    SetStyle {
        style: ColorStyle,
        #[serde(skip_serializing_if = "Option::is_none")]
        contrast: Option<ContrastMode>,
        #[serde(skip_serializing_if = "Option::is_none")]
        dark: Option<bool>,
    },
    SetSeed {
        /// `None` resets to wallpaper-extracted seed.
        seed_hex: Option<String>,
    },
    NotifyWallpaperSeed {
        seed_hex: String,
        #[serde(skip_serializing_if = "Option::is_none")]
        wallpaper_path: Option<String>,
    },
    SyncTheme {
        #[serde(default)]
        targets: Vec<SyncTarget>,
        #[serde(default)]
        force: bool,
    },
    RollbackTheme {
        #[serde(default)]
        targets: Vec<SyncTarget>,
    },

    // --- D-Bus Global AppMenu ---
    GetAppMenu {
        #[serde(skip_serializing_if = "Option::is_none")]
        window_id: Option<u64>,
        #[serde(skip_serializing_if = "Option::is_none")]
        pid: Option<u32>,
        #[serde(skip_serializing_if = "Option::is_none")]
        app_id: Option<String>,
    },
    ActivateAppMenuItem {
        service: String,
        object_path: String,
        item_id: i32,
    },

    // --- Unity Launcher Signals ---
    GetLauncherSignals,

    // --- DDC/CI External Monitor Brightness ---
    ListDdcOutputs,
    SetDdcBrightness {
        output: String,
        /// 0..=100 percentage.
        percent: u8,
    },

    // --- Clipboard Vault ---
    ListClips {
        #[serde(default = "default_clip_limit")]
        limit: u32,
        #[serde(default)]
        offset: u32,
    },
    SearchClips {
        query: String,
        #[serde(default = "default_clip_limit")]
        limit: u32,
    },
    GetClipBlob {
        clip_id: i64,
    },
    PinClip {
        clip_id: i64,
        pinned: bool,
    },
    DeleteClip {
        clip_id: i64,
    },
    WipeClips {
        #[serde(default)]
        include_pinned: bool,
    },
    SelectClip {
        clip_id: i64,
        #[serde(default)]
        paste: bool,
    },

    // --- Incremental File Search ---
    SearchFiles {
        query: String,
        #[serde(default = "default_file_limit")]
        limit: u32,
    },
    FileIndexStatus,

    // --- Calculator / Units / Colors / Timezones ---
    EvalCalc {
        expression: String,
    },

    // --- Capture / OCR / Eyedropper / PipeWire Recorder ---
    CaptureFrame {
        mode: CaptureMode,
        #[serde(skip_serializing_if = "Option::is_none")]
        output: Option<String>,
    },
    RunOcr {
        image: ShmAttachment,
        #[serde(skip_serializing_if = "Option::is_none")]
        crop: Option<RectPx>,
    },
    PickColor {
        #[serde(skip_serializing_if = "Option::is_none")]
        x: Option<i32>,
        #[serde(skip_serializing_if = "Option::is_none")]
        y: Option<i32>,
    },
    ToggleRecord {
        #[serde(default)]
        audio_sys: bool,
        #[serde(default)]
        audio_mic: bool,
        #[serde(skip_serializing_if = "Option::is_none")]
        output: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        region: Option<RectPx>,
    },
    RecordStatus,

    // --- Calendar (.ics Agenda) ---
    GetAgenda {
        /// ISO-8601 date `YYYY-MM-DD`.
        from_date: String,
        /// ISO-8601 date `YYYY-MM-DD` (inclusive).
        to_date: String,
    },

    // --- System Pulse ---
    GetSysPulse,

    // --- Wallpaper Subject Depth Matte (Lock / AOD) ---
    GetDepthMatte {
        wallpaper_path: String,
    },

    // --- Window Tiling Trigger ---
    TriggerTile {
        #[serde(skip_serializing_if = "Option::is_none")]
        layout: Option<TileLayout>,
    },
}

fn default_clip_limit() -> u32 {
    50
}

fn default_file_limit() -> u32 {
    30
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct RectPx {
    pub x: i32,
    pub y: i32,
    pub width: u32,
    pub height: u32,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub enum CaptureMode {
    Region,
    Window,
    Output,
    Ocr,
    PickColor,
}

/// Complete typed response payloads.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(tag = "type", content = "data", rename_all = "snake_case")]
pub enum Response {
    Pong {
        protocol_version: u32,
    },
    Ack,
    Status(DaemonStatus),
    Config(MaterialYouConfig),
    ConfigValue {
        key: String,
        value: serde_json::Value,
    },
    Palette(PalettePayload),
    SyncReport {
        applied: Vec<SyncTarget>,
        skipped: Vec<SyncTarget>,
        errors: BTreeMap<String, String>,
        elapsed_ms: u64,
    },
    RollbackReport {
        restored: Vec<SyncTarget>,
        errors: BTreeMap<String, String>,
    },
    AppMenu(Option<AppMenuTree>),
    LauncherSignals(Vec<LauncherSignal>),
    DdcOutputs(Vec<DdcOutput>),
    Clips(Vec<ClipItem>),
    ClipBlob(Option<ShmAttachment>),
    Files(Vec<FileHit>),
    FileIndexStatus {
        indexed_paths: u64,
        indexing: bool,
    },
    Calc(Option<CalcResult>),
    Capture(CaptureResult),
    Ocr(OcrResult),
    PickedColor(PickedColor),
    Record(RecordState),
    Agenda(Vec<AgendaEvent>),
    SysPulse(SysPulseSnapshot),
    DepthMatte(DepthMatteResult),
}

/// Unsolicited real-time events broadcast from `dmy-daemon` to subscribed clients.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(tag = "topic", content = "payload", rename_all = "snake_case")]
pub enum DaemonEvent {
    ConfigChanged {
        config: MaterialYouConfig,
        changed_keys: Vec<String>,
    },
    PaletteChanged(PalettePayload),
    ThemeSynced {
        applied: Vec<SyncTarget>,
        skipped: Vec<SyncTarget>,
        elapsed_ms: u64,
    },
    AppMenuChanged {
        window_id: Option<u64>,
        menu: Option<AppMenuTree>,
    },
    LauncherSignalChanged(LauncherSignal),
    DdcBrightnessChanged {
        output: String,
        percent: u8,
    },
    ClipboardChanged {
        latest: Option<ClipItem>,
        total_count: u64,
    },
    CaptureRequested {
        mode: CaptureMode,
    },
    RecordStateChanged(RecordState),
    AgendaChanged {
        event_count: u32,
    },
    SysPulseTick(SysPulseSnapshot),
    DepthMatteReady(DepthMatteResult),
    TileRequested {
        layout: TileLayout,
    },
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct DaemonStatus {
    pub version: String,
    pub protocol_version: u32,
    pub uptime_secs: u64,
    pub active_seed: String,
    pub style: ColorStyle,
    pub contrast: ContrastMode,
    pub dark: bool,
    pub connected_clients: u32,
    pub config_path: String,
    pub socket_path: String,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct PalettePayload {
    pub seed_hex: String,
    pub style: ColorStyle,
    pub contrast: ContrastMode,
    pub dark: bool,
    /// Full Material 3 roles as `#RRGGBB` keyed by camelCase role name.
    pub roles: BTreeMap<String, String>,
    /// Denial obsidian app surface overrides (`window_bg`, `view_bg`, `headerbar_bg`, `card_bg`, `popover_bg`).
    pub obsidian_surfaces: BTreeMap<String, String>,
    /// Harmonized 16-colour ANSI terminal palette (indices 0..16 as `#RRGGBB`).
    pub ansi_16: Vec<String>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct AppMenuTree {
    pub service: String,
    pub object_path: String,
    pub app_id: Option<String>,
    pub window_id: Option<u64>,
    pub pid: Option<u32>,
    pub items: Vec<AppMenuItem>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct AppMenuItem {
    pub id: i32,
    pub label: String,
    pub enabled: bool,
    pub visible: bool,
    pub is_separator: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub shortcut: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub toggle_type: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub toggle_state: Option<i32>,
    #[serde(default)]
    pub children: Vec<AppMenuItem>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct LauncherSignal {
    /// Desktop entry ID or normalized `app_id` (e.g. `org.mozilla.firefox`).
    pub app_id: String,
    pub progress_visible: bool,
    pub progress: f64,
    pub count_visible: bool,
    pub count: i64,
    pub urgent: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DdcOutput {
    pub id: String,
    pub name: String,
    pub i2c_bus: String,
    pub brightness: u8,
    pub max_brightness: u16,
    pub supports_ddc: bool,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ClipKind {
    Text,
    Code,
    Url,
    Color,
    Image,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ClipItem {
    pub id: i64,
    pub kind: ClipKind,
    pub preview: String,
    pub mime_type: String,
    pub byte_len: u64,
    pub pinned: bool,
    pub created_at_epoch_ms: i64,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub source_app: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub ocr_text: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub image_width: Option<u32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub image_height: Option<u32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub blob: Option<ShmAttachment>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct FileHit {
    pub path: String,
    pub name: String,
    pub is_dir: bool,
    pub size_bytes: u64,
    pub modified_epoch_secs: i64,
    pub score: i64,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct CalcResult {
    pub query: String,
    pub formatted: String,
    pub category: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub subtitle: Option<String>,
    /// Populated when the input is a colour (`#RRGGBB`, `0xFF...`, `rgb(...)`, `oklch(...)`).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub color_hex: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub color_rgb: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub color_oklch: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub nearest_m3_token: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CaptureResult {
    pub mode: CaptureMode,
    pub image: ShmAttachment,
    pub output: String,
    pub captured_at_epoch_ms: i64,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct OcrResult {
    pub full_text: String,
    pub lines: Vec<OcrLine>,
    pub elapsed_ms: u64,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct OcrLine {
    pub text: String,
    pub bounds: RectPx,
    pub confidence: f32,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PickedColor {
    pub hex: String,
    pub rgb: String,
    pub oklch: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub nearest_m3_token: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct RecordState {
    pub active: bool,
    pub elapsed_secs: u64,
    pub audio_sys: bool,
    pub audio_mic: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub output_path: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct AgendaEvent {
    pub uid: String,
    pub summary: String,
    pub start_iso: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub end_iso: Option<String>,
    pub all_day: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub location: Option<String>,
    pub calendar_name: String,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct SysPulseSnapshot {
    pub cpu_percent: f32,
    pub gpu_percent: Option<f32>,
    pub ram_used_bytes: u64,
    pub ram_total_bytes: u64,
    pub nvme_busy_percent: Option<f32>,
    pub sampled_at_epoch_ms: i64,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DepthMatteResult {
    pub wallpaper_path: String,
    pub has_subject: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub matte: Option<ShmAttachment>,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn request_and_event_ndjson_roundtrip() {
        let req = RequestEnvelope {
            id: 42,
            request: Request::SetStyle {
                style: ColorStyle::Vibrant,
                contrast: Some(ContrastMode::Medium),
                dark: Some(true),
            },
        };
        let line = serde_json::to_string(&req).unwrap();
        assert!(!line.contains('\n'));
        let decoded: RequestEnvelope = serde_json::from_str(&line).unwrap();
        assert_eq!(req, decoded);

        let frame = IpcFrame::Event {
            event: DaemonEvent::DdcBrightnessChanged {
                output: "DP-1".to_string(),
                percent: 72,
            },
        };
        let frame_line = serde_json::to_string(&frame).unwrap();
        let decoded_frame: IpcFrame = serde_json::from_str(&frame_line).unwrap();
        assert_eq!(frame, decoded_frame);
    }
}
