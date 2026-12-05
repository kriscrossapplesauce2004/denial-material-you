use std::fs;
use std::io::Write;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};

use anyhow::{Context, Result};
use dmy_proto::{
    ColorStyle, MaterialYouConfig, OmniboxMode,
    config::{CONFIG_SCHEMA_VERSION, ConfigError},
};
use notify::{Event, EventKind, RecommendedWatcher, RecursiveMode, Watcher};
use serde_json::Value as JsonValue;
use tokio::sync::mpsc;
use toml_edit::{Array, DocumentMut, Item, Table, Value};

use crate::paths::XdgDirs;

static TMP_SEQ: AtomicU64 = AtomicU64::new(0);

/// Default commented `material-you.toml` template (§2.2).
pub const DEFAULT_TOML_TEMPLATE: &str = r##"schema = 1

[palette]
style = "tonal-spot"          # tonal-spot | vibrant | expressive | fidelity | neutral | monochrome | rainbow | fruit-salad
contrast = "standard"         # standard | medium | high
seed_override = ""            # Optional "#RRGGBB" override; empty = live wallpaper seed
themed_icons = false          # Monochrome Material-tinted app icons in Launcher & Phone Home
dark = true

[glass]
refraction_scale = 1.0        # Multiplier on Impeller bevel refraction (0.0..1.5)
rim_tracking = true           # 30fps pointer-following + 14 deg/s idle drift specular rim
tint_strength = 0.09          # Primary tint ratio above WCAG readability floor
theme_reveal_ripple = true    # Expanding refractive circle when switching dark/light/wallpaper

[bar]
global_menu = true            # Show real D-Bus AppMenu on left; collapses to Window chip if none
hover_window_previews = true  # Live window thumbnail flyout on AppPill hover
show_media_wave = true

[quick_settings]
status_subtitles = false      # Optional 11px status line under 3x2 toggle labels
tinted_media_card = false     # Optional album-art-tinted media player
phone_two_step_pull = true    # Two-step compact -> expanded accordion pull on Phone
ddc_external_monitors = true  # Drive HDMI/DP monitor hardware brightness via DDC/CI

[omnibox]
default_mode = "panel"        # panel | full-screen
pinned_apps = ["org.mozilla.firefox", "kitty", "org.gnome.Nautilus"]
enable_calculator = true
enable_clipboard = true
enable_files = true
enable_emoji = true
clipboard_max_items = 500
clipboard_retention_days = 30

[desktop]
widgets_enabled = false       # Clean desktop by default; opt-in glass widgets
active_widgets = ["glance", "media"]
wallpaper_context_menu = true

[windowing]
drag_edge_snap_ghosts = true
default_tile_layout = "mosaic" # mosaic | master-stack | columns
minimize_to_pill = true

[sync]
enabled = true
targets = [
  "portal", "gtk3", "gtk4", "qt",
  "kitty", "foot", "ghostty", "alacritty",
  "vscode", "neovim", "vesktop"
]

[cursor]
accent_cursor = true
pour_animation = true
"##;

/// Loads `material-you.toml`, automatically migrating from legacy
/// `denial_material_you.json` on first run if `material-you.toml` does not
/// exist yet.
pub fn load_or_migrate(dirs: &XdgDirs) -> Result<MaterialYouConfig> {
    let toml_path = dirs.config_file();
    if toml_path.exists() {
        return load_from_path(&toml_path);
    }

    let mut cfg = MaterialYouConfig::default();
    let legacy_path = dirs.legacy_json_file();
    if legacy_path.exists()
        && let Ok(raw_json) = fs::read_to_string(&legacy_path)
        && let Ok(json) = serde_json::from_str::<JsonValue>(&raw_json)
    {
        migrate_legacy_json(&json, &mut cfg);
    }
    cfg.validate()?;

    // Materialize the default commented TOML file with migrated values.
    let mut doc: DocumentMut = DEFAULT_TOML_TEMPLATE
        .parse()
        .context("parse default TOML template")?;
    sync_doc_from_config(&mut doc, &cfg);
    write_atomic(&toml_path, doc.to_string().as_bytes())?;
    Ok(cfg)
}

/// Parses and validates `material-you.toml` from `path`.
pub fn load_from_path(path: &Path) -> Result<MaterialYouConfig> {
    let raw = fs::read_to_string(path)
        .with_context(|| format!("failed reading config at {}", path.display()))?;
    let cfg: MaterialYouConfig = toml::from_str(&raw)
        .with_context(|| format!("failed parsing TOML at {}", path.display()))?;
    cfg.validate()?;
    Ok(cfg)
}

/// Applies a single dot-key edit (`palette.style`, etc.) to `material-you.toml`
/// while preserving all comments, blank lines, and user formatting via `toml_edit`.
pub fn set_key_atomic(
    path: &Path,
    key: &str,
    raw_value: &str,
) -> Result<(MaterialYouConfig, Vec<String>)> {
    let mut cfg = if path.exists() {
        load_from_path(path)?
    } else {
        MaterialYouConfig::default()
    };
    let prev = cfg.clone();
    cfg.set_key_str(key, raw_value)?;

    let existing_text = if path.exists() {
        fs::read_to_string(path).unwrap_or_else(|_| DEFAULT_TOML_TEMPLATE.to_string())
    } else {
        DEFAULT_TOML_TEMPLATE.to_string()
    };
    let mut doc: DocumentMut = existing_text
        .parse()
        .unwrap_or_else(|_| DEFAULT_TOML_TEMPLATE.parse().expect("valid template"));

    let new_val = cfg.get_key(key)?;
    apply_json_value_to_doc(&mut doc, key, &new_val)?;
    write_atomic(path, doc.to_string().as_bytes())?;

    let diff = diff_config_keys(&prev, &cfg);
    Ok((cfg, diff))
}

/// Writes an entire [`MaterialYouConfig`] atomically while preserving existing
/// comments in `material-you.toml`.
pub fn save_config_atomic(path: &Path, next: &MaterialYouConfig) -> Result<Vec<String>> {
    next.validate()?;
    let prev = if path.exists() {
        load_from_path(path).unwrap_or_default()
    } else {
        MaterialYouConfig::default()
    };
    let existing_text = if path.exists() {
        fs::read_to_string(path).unwrap_or_else(|_| DEFAULT_TOML_TEMPLATE.to_string())
    } else {
        DEFAULT_TOML_TEMPLATE.to_string()
    };
    let mut doc: DocumentMut = existing_text
        .parse()
        .unwrap_or_else(|_| DEFAULT_TOML_TEMPLATE.parse().expect("valid template"));
    sync_doc_from_config(&mut doc, next);
    write_atomic(path, doc.to_string().as_bytes())?;
    Ok(diff_config_keys(&prev, next))
}

/// Computes the list of changed dot-separated keys between two configs.
pub fn diff_config_keys(old: &MaterialYouConfig, new: &MaterialYouConfig) -> Vec<String> {
    let old_val = serde_json::to_value(old).unwrap_or(JsonValue::Null);
    let new_val = serde_json::to_value(new).unwrap_or(JsonValue::Null);
    let mut changed = Vec::new();
    collect_diff("", &old_val, &new_val, &mut changed);
    changed
}

fn collect_diff(prefix: &str, a: &JsonValue, b: &JsonValue, out: &mut Vec<String>) {
    if a == b {
        return;
    }
    match (a, b) {
        (JsonValue::Object(ma), JsonValue::Object(mb)) => {
            for (k, vb) in mb {
                let path = if prefix.is_empty() {
                    k.clone()
                } else {
                    format!("{prefix}.{k}")
                };
                match ma.get(k) {
                    Some(va) => collect_diff(&path, va, vb, out),
                    None => out.push(path),
                }
            }
            for k in ma.keys() {
                if !mb.contains_key(k) {
                    let path = if prefix.is_empty() {
                        k.clone()
                    } else {
                        format!("{prefix}.{k}")
                    };
                    out.push(path);
                }
            }
        }
        _ => {
            if !prefix.is_empty() {
                out.push(prefix.to_string());
            }
        }
    }
}

fn migrate_legacy_json(json: &JsonValue, cfg: &mut MaterialYouConfig) {
    if let Some(style_str) = json.get("colorStyle").and_then(JsonValue::as_str)
        && let Some(style) = ColorStyle::parse_flexible(style_str)
    {
        cfg.palette.style = style;
    }
    if let Some(launcher) = json.get("launcher").and_then(JsonValue::as_str)
        && let Some(mode) = OmniboxMode::parse_flexible(launcher)
    {
        cfg.omnibox.default_mode = mode;
    }
    if let Some(arr) = json.get("pinnedApps").and_then(JsonValue::as_array) {
        let pinned: Vec<String> = arr
            .iter()
            .filter_map(JsonValue::as_str)
            .filter(|s| !s.is_empty())
            .map(ToOwned::to_owned)
            .collect();
        if !pinned.is_empty() {
            cfg.omnibox.pinned_apps = pinned;
        }
    }
}

fn sync_doc_from_config(doc: &mut DocumentMut, cfg: &MaterialYouConfig) {
    doc["schema"] = toml_edit::value(CONFIG_SCHEMA_VERSION as i64);
    let root = serde_json::to_value(cfg).unwrap_or(JsonValue::Null);
    if let JsonValue::Object(sections) = root {
        for (section, val) in sections {
            if section == "schema" {
                continue;
            }
            if let JsonValue::Object(fields) = val {
                for (field, fval) in fields {
                    let key = format!("{section}.{field}");
                    let _ = apply_json_value_to_doc(doc, &key, &fval);
                }
            }
        }
    }
}

fn apply_json_value_to_doc(
    doc: &mut DocumentMut,
    key: &str,
    val: &JsonValue,
) -> Result<(), ConfigError> {
    let mut parts = key.split('.');
    let first = parts
        .next()
        .ok_or_else(|| ConfigError::UnknownKey(key.to_string()))?;
    let second = parts.next();

    let toml_val = json_to_toml_value(val);
    match second {
        None => {
            doc[first] = Item::Value(toml_val);
        }
        Some(field) => {
            if !doc.contains_key(first) {
                doc[first] = Item::Table(Table::new());
            }
            if let Some(tbl) = doc[first].as_table_mut() {
                if let Some(existing) = tbl.get_mut(field)
                    && let Some(existing_val) = existing.as_value_mut()
                {
                    // Preserve inline comment/suffix decor!
                    let decor = existing_val.decor().clone();
                    let mut replacement = toml_val;
                    *replacement.decor_mut() = decor;
                    *existing_val = replacement;
                } else {
                    tbl[field] = Item::Value(toml_val);
                }
            }
        }
    }
    Ok(())
}

fn json_to_toml_value(val: &JsonValue) -> Value {
    match val {
        JsonValue::Bool(b) => Value::from(*b),
        JsonValue::Number(n) => {
            if let Some(i) = n.as_i64() {
                Value::from(i)
            } else if let Some(u) = n.as_u64() {
                Value::from(u as i64)
            } else {
                Value::from(n.as_f64().unwrap_or(0.0))
            }
        }
        JsonValue::String(s) => Value::from(s.as_str()),
        JsonValue::Array(items) => {
            let mut arr = Array::new();
            for item in items {
                arr.push(json_to_toml_value(item));
            }
            Value::Array(arr)
        }
        _ => Value::from(""),
    }
}

/// Atomically writes `bytes` to `target_path`, resolving symlinks so symlinks
/// are preserved, preserving file mode, `fsync`ing the temp file, and renaming
/// it into place.
pub fn write_atomic(target_path: &Path, bytes: &[u8]) -> Result<()> {
    let resolved: PathBuf = match fs::symlink_metadata(target_path) {
        Ok(meta) if meta.file_type().is_symlink() => {
            let link = fs::read_link(target_path)?;
            if link.is_absolute() {
                link
            } else {
                target_path
                    .parent()
                    .unwrap_or_else(|| Path::new("."))
                    .join(link)
            }
        }
        _ => target_path.to_path_buf(),
    };

    let parent = resolved
        .parent()
        .context("target path has no parent directory")?;
    fs::create_dir_all(parent)
        .with_context(|| format!("failed creating parent dir {}", parent.display()))?;

    let existing_mode = fs::metadata(&resolved).ok().map(|m| m.permissions().mode());

    let seq = TMP_SEQ.fetch_add(1, Ordering::Relaxed);
    let tmp_name = format!(".dmy-tmp-{}-{seq}", std::process::id());
    let tmp_path = parent.join(tmp_name);

    let write_res = (|| -> Result<()> {
        let mut file = fs::File::create(&tmp_path)
            .with_context(|| format!("failed creating temp file {}", tmp_path.display()))?;
        file.write_all(bytes)?;
        if let Some(mode) = existing_mode {
            file.set_permissions(fs::Permissions::from_mode(mode))?;
        }
        file.sync_all()?;
        drop(file);
        fs::rename(&tmp_path, &resolved).with_context(|| {
            format!(
                "failed atomic rename {} -> {}",
                tmp_path.display(),
                resolved.display()
            )
        })?;
        Ok(())
    })();

    if write_res.is_err() {
        let _ = fs::remove_file(&tmp_path);
    }
    write_res
}

/// Spawns an `inotify` watcher on `config_path`'s parent directory, sending a
/// notification on `tx` whenever `config_path` is modified or atomically replaced.
pub fn watch_config(
    config_path: PathBuf,
) -> Result<(RecommendedWatcher, mpsc::UnboundedReceiver<()>)> {
    let parent = config_path
        .parent()
        .context("config path has no parent")?
        .to_path_buf();
    fs::create_dir_all(&parent)?;
    let target_name = config_path.file_name().map(|n| n.to_os_string());
    let (tx, rx) = mpsc::unbounded_channel();

    let mut watcher = notify::recommended_watcher(move |res: notify::Result<Event>| {
        if let Ok(event) = res {
            let relevant_kind = matches!(
                event.kind,
                EventKind::Modify(_) | EventKind::Create(_) | EventKind::Any
            );
            if !relevant_kind {
                return;
            }
            let hits_target = event.paths.iter().any(|p| {
                p == &config_path
                    || (target_name.is_some()
                        && p.file_name().map(|n| n.to_os_string()) == target_name)
            });
            if hits_target {
                let _ = tx.send(());
            }
        }
    })?;
    watcher.watch(&parent, RecursiveMode::NonRecursive)?;
    Ok((watcher, rx))
}

#[cfg(test)]
mod tests {
    use super::*;
    use tempfile::TempDir;

    #[test]
    fn migrates_legacy_json_and_preserves_comments_on_edit() {
        let tmp = TempDir::new().unwrap();
        let dirs = XdgDirs::from_root(tmp.path());

        let legacy = dirs.legacy_json_file();
        fs::create_dir_all(legacy.parent().unwrap()).unwrap();
        fs::write(
            &legacy,
            r#"{"colorStyle": "expressive", "launcher": "fullScreen", "pinnedApps": ["kitty", "firefox"]}"#,
        )
        .unwrap();

        let cfg = load_or_migrate(&dirs).unwrap();
        assert_eq!(cfg.palette.style, ColorStyle::Expressive);
        assert_eq!(cfg.omnibox.default_mode, OmniboxMode::FullScreen);
        assert_eq!(cfg.omnibox.pinned_apps, vec!["kitty", "firefox"]);

        // Add a custom user comment and edit another key: comment must survive!
        let toml_path = dirs.config_file();
        let mut raw = fs::read_to_string(&toml_path).unwrap();
        raw.insert_str(0, "# My custom user header comment\n");
        fs::write(&toml_path, raw).unwrap();

        let (updated, diff) = set_key_atomic(&toml_path, "palette.style", "vibrant").unwrap();
        assert_eq!(updated.palette.style, ColorStyle::Vibrant);
        assert_eq!(diff, vec!["palette.style"]);

        let after = fs::read_to_string(&toml_path).unwrap();
        assert!(after.contains("# My custom user header comment"));
        assert!(after.contains("# tonal-spot | vibrant"));
    }

    #[tokio::test]
    async fn inotify_hot_reload_detects_atomic_update_fast() {
        let tmp = TempDir::new().unwrap();
        let dirs = XdgDirs::from_root(tmp.path());
        let _ = load_or_migrate(&dirs).unwrap();
        let path = dirs.config_file();

        let (_watcher, mut rx) = watch_config(path.clone()).unwrap();
        let start = std::time::Instant::now();
        let _ = set_key_atomic(&path, "glass.rim_tracking", "false").unwrap();

        let got = tokio::time::timeout(std::time::Duration::from_millis(500), rx.recv()).await;
        assert!(got.is_ok(), "expected inotify reload event");
        assert!(start.elapsed() < std::time::Duration::from_millis(250));
    }
}
