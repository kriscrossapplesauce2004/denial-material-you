use serde::{Deserialize, Serialize};
use thiserror::Error;

/// Current configuration schema version.
pub const CONFIG_SCHEMA_VERSION: u32 = 1;

#[derive(Debug, Error)]
pub enum ConfigError {
    #[error("unsupported config schema version {0} (expected {CONFIG_SCHEMA_VERSION})")]
    UnsupportedSchema(u32),
    #[error("invalid hex seed override `{0}` (expected empty or #RRGGBB)")]
    InvalidSeedOverride(String),
    #[error("`{key}` value {value} out of range [{min}, {max}]")]
    OutOfRange {
        key: &'static str,
        value: f64,
        min: f64,
        max: f64,
    },
    #[error("unknown config key `{0}`")]
    UnknownKey(String),
    #[error("invalid value `{value}` for key `{key}`: {reason}")]
    InvalidValue {
        key: String,
        value: String,
        reason: String,
    },
}

/// Material 3 DynamicScheme style.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize, Default)]
#[serde(rename_all = "kebab-case")]
pub enum ColorStyle {
    #[default]
    TonalSpot,
    Vibrant,
    Expressive,
    Fidelity,
    Neutral,
    Monochrome,
    Rainbow,
    FruitSalad,
}

impl ColorStyle {
    pub const ALL: [ColorStyle; 8] = [
        Self::TonalSpot,
        Self::Vibrant,
        Self::Expressive,
        Self::Fidelity,
        Self::Neutral,
        Self::Monochrome,
        Self::Rainbow,
        Self::FruitSalad,
    ];

    /// Parses kebab-case (`tonal-spot`) or camelCase (`tonalSpot`) legacy JSON keys.
    pub fn parse_flexible(raw: &str) -> Option<Self> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "tonal-spot" | "tonalspot" | "tonal_spot" => Some(Self::TonalSpot),
            "vibrant" => Some(Self::Vibrant),
            "expressive" => Some(Self::Expressive),
            "fidelity" => Some(Self::Fidelity),
            "neutral" => Some(Self::Neutral),
            "monochrome" => Some(Self::Monochrome),
            "rainbow" => Some(Self::Rainbow),
            "fruit-salad" | "fruitsalad" | "fruit_salad" => Some(Self::FruitSalad),
            _ => None,
        }
    }

    pub fn as_kebab(self) -> &'static str {
        match self {
            Self::TonalSpot => "tonal-spot",
            Self::Vibrant => "vibrant",
            Self::Expressive => "expressive",
            Self::Fidelity => "fidelity",
            Self::Neutral => "neutral",
            Self::Monochrome => "monochrome",
            Self::Rainbow => "rainbow",
            Self::FruitSalad => "fruit-salad",
        }
    }

    pub fn as_camel(self) -> &'static str {
        match self {
            Self::TonalSpot => "tonalSpot",
            Self::Vibrant => "vibrant",
            Self::Expressive => "expressive",
            Self::Fidelity => "fidelity",
            Self::Neutral => "neutral",
            Self::Monochrome => "monochrome",
            Self::Rainbow => "rainbow",
            Self::FruitSalad => "fruitSalad",
        }
    }
}

/// Contrast level for Material 3 DynamicScheme.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize, Default)]
#[serde(rename_all = "kebab-case")]
pub enum ContrastMode {
    #[default]
    Standard,
    Medium,
    High,
}

impl ContrastMode {
    pub fn as_level(self) -> f64 {
        match self {
            Self::Standard => 0.0,
            Self::Medium => 0.5,
            Self::High => 1.0,
        }
    }

    pub fn parse_str(raw: &str) -> Option<Self> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "standard" => Some(Self::Standard),
            "medium" => Some(Self::Medium),
            "high" => Some(Self::High),
            _ => None,
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            Self::Standard => "standard",
            Self::Medium => "medium",
            Self::High => "high",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize, Default)]
#[serde(rename_all = "kebab-case")]
pub enum OmniboxMode {
    #[default]
    Panel,
    FullScreen,
}

impl OmniboxMode {
    pub fn parse_flexible(raw: &str) -> Option<Self> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "panel" => Some(Self::Panel),
            "full-screen" | "fullscreen" | "full_screen" => Some(Self::FullScreen),
            _ => None,
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            Self::Panel => "panel",
            Self::FullScreen => "full-screen",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize, Default)]
#[serde(rename_all = "kebab-case")]
pub enum TileLayout {
    #[default]
    Mosaic,
    MasterStack,
    Columns,
}

impl TileLayout {
    pub fn parse_flexible(raw: &str) -> Option<Self> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "mosaic" => Some(Self::Mosaic),
            "master-stack" | "master" | "master_stack" => Some(Self::MasterStack),
            "columns" | "cols" => Some(Self::Columns),
            _ => None,
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            Self::Mosaic => "mosaic",
            Self::MasterStack => "master-stack",
            Self::Columns => "columns",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub enum SyncTarget {
    Denial,
    Portal,
    Gtk3,
    Gtk4,
    Qt,
    Kitty,
    Foot,
    Ghostty,
    Alacritty,
    Vscode,
    Neovim,
    Firefox,
    Vesktop,
    Icons,
}

impl SyncTarget {
    pub const ALL: [SyncTarget; 14] = [
        Self::Denial,
        Self::Portal,
        Self::Gtk3,
        Self::Gtk4,
        Self::Qt,
        Self::Kitty,
        Self::Foot,
        Self::Ghostty,
        Self::Alacritty,
        Self::Vscode,
        Self::Neovim,
        Self::Firefox,
        Self::Vesktop,
        Self::Icons,
    ];

    pub fn parse_str(raw: &str) -> Option<Self> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "denial" => Some(Self::Denial),
            "portal" => Some(Self::Portal),
            "gtk3" => Some(Self::Gtk3),
            "gtk4" => Some(Self::Gtk4),
            "qt" | "qt5" | "qt6" => Some(Self::Qt),
            "kitty" => Some(Self::Kitty),
            "foot" => Some(Self::Foot),
            "ghostty" => Some(Self::Ghostty),
            "alacritty" => Some(Self::Alacritty),
            "vscode" | "code" | "code-oss" => Some(Self::Vscode),
            "neovim" | "nvim" => Some(Self::Neovim),
            "firefox" | "zen" => Some(Self::Firefox),
            "vesktop" | "discord" => Some(Self::Vesktop),
            "icons" => Some(Self::Icons),
            _ => None,
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            Self::Denial => "denial",
            Self::Portal => "portal",
            Self::Gtk3 => "gtk3",
            Self::Gtk4 => "gtk4",
            Self::Qt => "qt",
            Self::Kitty => "kitty",
            Self::Foot => "foot",
            Self::Ghostty => "ghostty",
            Self::Alacritty => "alacritty",
            Self::Vscode => "vscode",
            Self::Neovim => "neovim",
            Self::Firefox => "firefox",
            Self::Vesktop => "vesktop",
            Self::Icons => "icons",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct MaterialYouConfig {
    pub schema: u32,
    pub palette: PaletteConfig,
    pub glass: GlassConfig,
    pub bar: BarConfig,
    pub quick_settings: QuickSettingsConfig,
    pub omnibox: OmniboxConfig,
    pub desktop: DesktopConfig,
    pub windowing: WindowingConfig,
    pub sync: SyncConfig,
    pub cursor: CursorConfig,
}

impl Default for MaterialYouConfig {
    fn default() -> Self {
        Self {
            schema: CONFIG_SCHEMA_VERSION,
            palette: PaletteConfig::default(),
            glass: GlassConfig::default(),
            bar: BarConfig::default(),
            quick_settings: QuickSettingsConfig::default(),
            omnibox: OmniboxConfig::default(),
            desktop: DesktopConfig::default(),
            windowing: WindowingConfig::default(),
            sync: SyncConfig::default(),
            cursor: CursorConfig::default(),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct PaletteConfig {
    pub style: ColorStyle,
    pub contrast: ContrastMode,
    pub seed_override: String,
    pub themed_icons: bool,
    pub dark: bool,
}

impl Default for PaletteConfig {
    fn default() -> Self {
        Self {
            style: ColorStyle::TonalSpot,
            contrast: ContrastMode::Standard,
            seed_override: String::new(),
            themed_icons: false,
            dark: true,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct GlassConfig {
    pub refraction_scale: f64,
    pub rim_tracking: bool,
    pub tint_strength: f64,
    pub theme_reveal_ripple: bool,
}

impl Default for GlassConfig {
    fn default() -> Self {
        Self {
            refraction_scale: 1.0,
            rim_tracking: true,
            tint_strength: 0.09,
            theme_reveal_ripple: true,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct BarConfig {
    pub global_menu: bool,
    pub hover_window_previews: bool,
    pub show_media_wave: bool,
}

impl Default for BarConfig {
    fn default() -> Self {
        Self {
            global_menu: true,
            hover_window_previews: true,
            show_media_wave: true,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct QuickSettingsConfig {
    pub status_subtitles: bool,
    pub tinted_media_card: bool,
    pub phone_two_step_pull: bool,
    pub ddc_external_monitors: bool,
}

impl Default for QuickSettingsConfig {
    fn default() -> Self {
        Self {
            status_subtitles: false,
            tinted_media_card: false,
            phone_two_step_pull: true,
            ddc_external_monitors: true,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct OmniboxConfig {
    pub default_mode: OmniboxMode,
    pub pinned_apps: Vec<String>,
    pub enable_calculator: bool,
    pub enable_clipboard: bool,
    pub enable_files: bool,
    pub enable_emoji: bool,
    pub clipboard_max_items: u32,
    pub clipboard_retention_days: u32,
}

impl Default for OmniboxConfig {
    fn default() -> Self {
        Self {
            default_mode: OmniboxMode::Panel,
            pinned_apps: vec![
                "org.mozilla.firefox".to_string(),
                "kitty".to_string(),
                "org.gnome.Nautilus".to_string(),
            ],
            enable_calculator: true,
            enable_clipboard: true,
            enable_files: true,
            enable_emoji: true,
            clipboard_max_items: 500,
            clipboard_retention_days: 30,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct DesktopConfig {
    pub widgets_enabled: bool,
    pub active_widgets: Vec<String>,
    pub wallpaper_context_menu: bool,
}

impl Default for DesktopConfig {
    fn default() -> Self {
        Self {
            widgets_enabled: false,
            active_widgets: vec!["glance".to_string(), "media".to_string()],
            wallpaper_context_menu: true,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct WindowingConfig {
    pub drag_edge_snap_ghosts: bool,
    pub default_tile_layout: TileLayout,
    pub minimize_to_pill: bool,
}

impl Default for WindowingConfig {
    fn default() -> Self {
        Self {
            drag_edge_snap_ghosts: true,
            default_tile_layout: TileLayout::Mosaic,
            minimize_to_pill: true,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct SyncConfig {
    pub enabled: bool,
    pub targets: Vec<SyncTarget>,
}

impl Default for SyncConfig {
    fn default() -> Self {
        Self {
            enabled: true,
            targets: vec![
                SyncTarget::Portal,
                SyncTarget::Gtk3,
                SyncTarget::Gtk4,
                SyncTarget::Qt,
                SyncTarget::Kitty,
                SyncTarget::Foot,
                SyncTarget::Ghostty,
                SyncTarget::Alacritty,
                SyncTarget::Vscode,
                SyncTarget::Neovim,
                SyncTarget::Vesktop,
            ],
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct CursorConfig {
    pub accent_cursor: bool,
    pub pour_animation: bool,
}

impl Default for CursorConfig {
    fn default() -> Self {
        Self {
            accent_cursor: true,
            pour_animation: true,
        }
    }
}

/// Parses `#RRGGBB` or `RRGGBB` into an opaque `0xFFRRGGBB` ARGB integer.
pub fn parse_hex_rgb(input: &str) -> Option<u32> {
    let hex = input.trim().strip_prefix('#').unwrap_or(input.trim());
    if hex.len() != 6 || !hex.bytes().all(|b| b.is_ascii_hexdigit()) {
        return None;
    }
    u32::from_str_radix(hex, 16)
        .ok()
        .map(|rgb| 0xFF00_0000 | rgb)
}

/// Formats an ARGB integer as `#RRGGBB` (uppercase).
pub fn format_hex_rgb(argb: u32) -> String {
    format!("#{:06X}", argb & 0x00FF_FFFF)
}

impl MaterialYouConfig {
    pub fn validate(&self) -> Result<(), ConfigError> {
        if self.schema != CONFIG_SCHEMA_VERSION {
            return Err(ConfigError::UnsupportedSchema(self.schema));
        }
        if !self.palette.seed_override.is_empty()
            && parse_hex_rgb(&self.palette.seed_override).is_none()
        {
            return Err(ConfigError::InvalidSeedOverride(
                self.palette.seed_override.clone(),
            ));
        }
        if !(0.0..=1.5).contains(&self.glass.refraction_scale) {
            return Err(ConfigError::OutOfRange {
                key: "glass.refraction_scale",
                value: self.glass.refraction_scale,
                min: 0.0,
                max: 1.5,
            });
        }
        if !(0.0..=1.0).contains(&self.glass.tint_strength) {
            return Err(ConfigError::OutOfRange {
                key: "glass.tint_strength",
                value: self.glass.tint_strength,
                min: 0.0,
                max: 1.0,
            });
        }
        Ok(())
    }

    /// Reads a dot-separated config key (e.g. `palette.style`) as a JSON value.
    pub fn get_key(&self, key: &str) -> Result<serde_json::Value, ConfigError> {
        let root = serde_json::to_value(self).map_err(|e| ConfigError::InvalidValue {
            key: key.to_string(),
            value: String::new(),
            reason: e.to_string(),
        })?;
        let mut cursor = &root;
        for part in key.split('.') {
            cursor = cursor
                .get(part)
                .ok_or_else(|| ConfigError::UnknownKey(key.to_string()))?;
        }
        Ok(cursor.clone())
    }

    /// Applies a dot-separated key/value string mutation (used by `dmyctl config set`).
    pub fn set_key_str(&mut self, key: &str, raw_value: &str) -> Result<(), ConfigError> {
        let parse_bool = |v: &str| -> Result<bool, ConfigError> {
            match v.trim().to_ascii_lowercase().as_str() {
                "true" | "1" | "yes" | "on" => Ok(true),
                "false" | "0" | "no" | "off" => Ok(false),
                _ => Err(ConfigError::InvalidValue {
                    key: key.to_string(),
                    value: v.to_string(),
                    reason: "expected boolean".to_string(),
                }),
            }
        };
        let parse_f64 = |v: &str| -> Result<f64, ConfigError> {
            v.trim()
                .parse::<f64>()
                .map_err(|e| ConfigError::InvalidValue {
                    key: key.to_string(),
                    value: v.to_string(),
                    reason: e.to_string(),
                })
        };
        let parse_u32 = |v: &str| -> Result<u32, ConfigError> {
            v.trim()
                .parse::<u32>()
                .map_err(|e| ConfigError::InvalidValue {
                    key: key.to_string(),
                    value: v.to_string(),
                    reason: e.to_string(),
                })
        };

        let mut next = self.clone();
        match key {
            "palette.style" => {
                next.palette.style = ColorStyle::parse_flexible(raw_value).ok_or_else(|| {
                    ConfigError::InvalidValue {
                        key: key.to_string(),
                        value: raw_value.to_string(),
                        reason: "unknown color style".to_string(),
                    }
                })?;
            }
            "palette.contrast" => {
                next.palette.contrast = ContrastMode::parse_str(raw_value).ok_or_else(|| {
                    ConfigError::InvalidValue {
                        key: key.to_string(),
                        value: raw_value.to_string(),
                        reason: "expected standard|medium|high".to_string(),
                    }
                })?;
            }
            "palette.seed_override" => {
                let trimmed = raw_value.trim();
                if trimmed.is_empty() {
                    next.palette.seed_override.clear();
                } else {
                    let argb = parse_hex_rgb(trimmed)
                        .ok_or_else(|| ConfigError::InvalidSeedOverride(trimmed.to_string()))?;
                    next.palette.seed_override = format_hex_rgb(argb);
                }
            }
            "palette.themed_icons" => next.palette.themed_icons = parse_bool(raw_value)?,
            "palette.dark" => next.palette.dark = parse_bool(raw_value)?,
            "glass.refraction_scale" => next.glass.refraction_scale = parse_f64(raw_value)?,
            "glass.rim_tracking" => next.glass.rim_tracking = parse_bool(raw_value)?,
            "glass.tint_strength" => next.glass.tint_strength = parse_f64(raw_value)?,
            "glass.theme_reveal_ripple" => next.glass.theme_reveal_ripple = parse_bool(raw_value)?,
            "bar.global_menu" => next.bar.global_menu = parse_bool(raw_value)?,
            "bar.hover_window_previews" => next.bar.hover_window_previews = parse_bool(raw_value)?,
            "bar.show_media_wave" => next.bar.show_media_wave = parse_bool(raw_value)?,
            "quick_settings.status_subtitles" => {
                next.quick_settings.status_subtitles = parse_bool(raw_value)?
            }
            "quick_settings.tinted_media_card" => {
                next.quick_settings.tinted_media_card = parse_bool(raw_value)?
            }
            "quick_settings.phone_two_step_pull" => {
                next.quick_settings.phone_two_step_pull = parse_bool(raw_value)?
            }
            "quick_settings.ddc_external_monitors" => {
                next.quick_settings.ddc_external_monitors = parse_bool(raw_value)?
            }
            "omnibox.default_mode" => {
                next.omnibox.default_mode =
                    OmniboxMode::parse_flexible(raw_value).ok_or_else(|| {
                        ConfigError::InvalidValue {
                            key: key.to_string(),
                            value: raw_value.to_string(),
                            reason: "expected panel|full-screen".to_string(),
                        }
                    })?;
            }
            "omnibox.pinned_apps" => {
                next.omnibox.pinned_apps = raw_value
                    .split(',')
                    .map(str::trim)
                    .filter(|s| !s.is_empty())
                    .map(ToOwned::to_owned)
                    .collect();
            }
            "omnibox.enable_calculator" => next.omnibox.enable_calculator = parse_bool(raw_value)?,
            "omnibox.enable_clipboard" => next.omnibox.enable_clipboard = parse_bool(raw_value)?,
            "omnibox.enable_files" => next.omnibox.enable_files = parse_bool(raw_value)?,
            "omnibox.enable_emoji" => next.omnibox.enable_emoji = parse_bool(raw_value)?,
            "omnibox.clipboard_max_items" => {
                next.omnibox.clipboard_max_items = parse_u32(raw_value)?
            }
            "omnibox.clipboard_retention_days" => {
                next.omnibox.clipboard_retention_days = parse_u32(raw_value)?
            }
            "desktop.widgets_enabled" => next.desktop.widgets_enabled = parse_bool(raw_value)?,
            "desktop.active_widgets" => {
                next.desktop.active_widgets = raw_value
                    .split(',')
                    .map(str::trim)
                    .filter(|s| !s.is_empty())
                    .map(ToOwned::to_owned)
                    .collect();
            }
            "desktop.wallpaper_context_menu" => {
                next.desktop.wallpaper_context_menu = parse_bool(raw_value)?
            }
            "windowing.drag_edge_snap_ghosts" => {
                next.windowing.drag_edge_snap_ghosts = parse_bool(raw_value)?
            }
            "windowing.default_tile_layout" => {
                next.windowing.default_tile_layout = TileLayout::parse_flexible(raw_value)
                    .ok_or_else(|| ConfigError::InvalidValue {
                        key: key.to_string(),
                        value: raw_value.to_string(),
                        reason: "expected mosaic|master-stack|columns".to_string(),
                    })?;
            }
            "windowing.minimize_to_pill" => {
                next.windowing.minimize_to_pill = parse_bool(raw_value)?
            }
            "sync.enabled" => next.sync.enabled = parse_bool(raw_value)?,
            "sync.targets" => {
                let mut targets = Vec::new();
                for part in raw_value
                    .split(',')
                    .map(str::trim)
                    .filter(|s| !s.is_empty())
                {
                    let target =
                        SyncTarget::parse_str(part).ok_or_else(|| ConfigError::InvalidValue {
                            key: key.to_string(),
                            value: part.to_string(),
                            reason: "unknown sync target".to_string(),
                        })?;
                    if !targets.contains(&target) {
                        targets.push(target);
                    }
                }
                next.sync.targets = targets;
            }
            "cursor.accent_cursor" => next.cursor.accent_cursor = parse_bool(raw_value)?,
            "cursor.pour_animation" => next.cursor.pour_animation = parse_bool(raw_value)?,
            _ => return Err(ConfigError::UnknownKey(key.to_string())),
        }

        next.validate()?;
        *self = next;
        Ok(())
    }

    /// Generates the canonical commented default TOML file content (§2.2).
    pub fn to_default_toml(&self) -> String {
        toml::to_string_pretty(self).unwrap_or_default()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn default_config_roundtrips_toml_and_validates() {
        let cfg = MaterialYouConfig::default();
        cfg.validate().expect("default config is valid");
        let serialized = toml::to_string_pretty(&cfg).expect("serialize toml");
        let parsed: MaterialYouConfig = toml::from_str(&serialized).expect("parse toml");
        assert_eq!(cfg, parsed);
    }

    #[test]
    fn set_and_get_keys_validate_ranges() {
        let mut cfg = MaterialYouConfig::default();
        cfg.set_key_str("palette.style", "vibrant").unwrap();
        assert_eq!(cfg.palette.style, ColorStyle::Vibrant);
        assert_eq!(cfg.get_key("palette.style").unwrap(), "vibrant");

        cfg.set_key_str("palette.seed_override", "#d0bcff").unwrap();
        assert_eq!(cfg.palette.seed_override, "#D0BCFF");

        assert!(cfg.set_key_str("glass.refraction_scale", "2.5").is_err());
        assert!(
            cfg.set_key_str("palette.seed_override", "not-a-color")
                .is_err()
        );
        assert!(cfg.set_key_str("unknown.key", "1").is_err());
    }
}
