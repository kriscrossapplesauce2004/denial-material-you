//! Shared protocol messages, TOML configuration schema, and validation for
//! `dmy-daemon`, `dmyctl`, and the `denial_material_you` Flutter shell plugin.

pub mod config;
pub mod ipc;

pub use config::{
    BarConfig, ColorStyle, ConfigError, ContrastMode, CursorConfig, DesktopConfig, GlassConfig,
    MaterialYouConfig, OmniboxConfig, OmniboxMode, PaletteConfig, QuickSettingsConfig, SyncConfig,
    SyncTarget, TileLayout, WindowingConfig,
};
pub use ipc::{
    AgendaEvent, AppMenuItem, AppMenuTree, CalcResult, CaptureMode, CaptureResult, ClipItem,
    ClipKind, DaemonEvent, DaemonStatus, DdcOutput, DepthMatteResult, FileHit, IpcFrame,
    LauncherSignal, OcrLine, OcrResult, PalettePayload, PickedColor, RecordState, Request,
    RequestEnvelope, Response, ResponseEnvelope, ShmAttachment, ShmKind, SysPulseSnapshot,
};
