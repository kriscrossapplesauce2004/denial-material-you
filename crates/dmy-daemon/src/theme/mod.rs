pub mod adapters;
pub mod managed;

use std::collections::BTreeMap;
use std::time::Instant;

use anyhow::Result;
use dmy_color::MaterialYouPalette;
use dmy_proto::{MaterialYouConfig, SyncTarget};

use crate::paths::XdgDirs;
use crate::theme::managed::{ThemeLedger, WriteOutcome};

#[derive(Debug, Clone)]
pub struct SyncOutcome {
    pub applied: Vec<SyncTarget>,
    pub skipped: Vec<SyncTarget>,
    pub errors: BTreeMap<String, String>,
    pub elapsed_ms: u64,
}

#[derive(Debug, Clone)]
pub struct RollbackOutcome {
    pub restored: Vec<SyncTarget>,
    pub errors: BTreeMap<String, String>,
}

/// Synchronizes all enabled (or explicitly requested) Chameleon targets in
/// `<50 ms` using atomic managed-block writes and the rollback ledger.
pub fn sync_all(
    palette: &MaterialYouPalette,
    cfg: &MaterialYouConfig,
    dirs: &XdgDirs,
    requested: &[SyncTarget],
    force: bool,
) -> Result<SyncOutcome> {
    let start = Instant::now();
    let ledger_path = dirs.theme_ledger_path();
    let mut ledger = ThemeLedger::load(&ledger_path);

    let targets: Vec<SyncTarget> = if !requested.is_empty() {
        requested.to_vec()
    } else if !cfg.sync.enabled {
        return Ok(SyncOutcome {
            applied: Vec::new(),
            skipped: Vec::new(),
            errors: BTreeMap::new(),
            elapsed_ms: 0,
        });
    } else {
        let mut list = cfg.sync.targets.clone();
        if cfg.palette.themed_icons && !list.contains(&SyncTarget::Icons) {
            list.push(SyncTarget::Icons);
        }
        list
    };

    let mut applied = Vec::new();
    let mut skipped = Vec::new();
    let mut errors = BTreeMap::new();

    for target in targets {
        match adapters::apply_target(target, palette, dirs, &mut ledger, force) {
            Ok(WriteOutcome::Applied) => applied.push(target),
            Ok(WriteOutcome::Skipped) => skipped.push(target),
            Err(err) => {
                errors.insert(target.as_str().to_string(), err.to_string());
            }
        }
    }

    ledger.save(&ledger_path)?;

    Ok(SyncOutcome {
        applied,
        skipped,
        errors,
        elapsed_ms: start.elapsed().as_millis() as u64,
    })
}

/// Rolls back either the requested targets or every target recorded in
/// `theme-ledger.json`, cleanly stripping managed blocks and restoring original
/// JSON keys.
pub fn rollback_targets(dirs: &XdgDirs, requested: &[SyncTarget]) -> Result<RollbackOutcome> {
    let ledger_path = dirs.theme_ledger_path();
    let mut ledger = ThemeLedger::load(&ledger_path);

    let targets: Vec<SyncTarget> = if !requested.is_empty() {
        requested.to_vec()
    } else {
        ledger
            .entries
            .keys()
            .filter_map(|k| SyncTarget::parse_str(k))
            .collect()
    };

    let mut restored = Vec::new();
    let mut errors = BTreeMap::new();

    for target in targets {
        match ledger.rollback_target(target) {
            Ok(true) => restored.push(target),
            Ok(false) => {}
            Err(err) => {
                errors.insert(target.as_str().to_string(), err.to_string());
            }
        }
    }

    ledger.save(&ledger_path)?;
    Ok(RollbackOutcome { restored, errors })
}

#[cfg(test)]
mod tests {
    use super::*;
    use dmy_proto::{ColorStyle, ContrastMode};
    use std::fs;
    use std::os::unix::fs::symlink;
    use tempfile::TempDir;

    #[test]
    fn full_chameleon_sync_idempotent_skip_and_rollback_under_50ms() {
        let tmp = TempDir::new().unwrap();
        let dirs = XdgDirs::from_root(tmp.path());

        // Pre-seed user configs including a symlinked kitty.conf and existing VS Code JSON.
        let real_kitty = tmp.path().join("dotfiles/kitty.conf");
        fs::create_dir_all(real_kitty.parent().unwrap()).unwrap();
        fs::write(&real_kitty, "font_size 13.0\n").unwrap();
        let kitty_link = dirs.config_home.join("kitty/kitty.conf");
        fs::create_dir_all(kitty_link.parent().unwrap()).unwrap();
        symlink(&real_kitty, &kitty_link).unwrap();

        let vscode_settings = dirs.config_home.join("Code - OSS/User/settings.json");
        fs::create_dir_all(vscode_settings.parent().unwrap()).unwrap();
        fs::write(&vscode_settings, "{\n  \"editor.fontSize\": 14\n}\n").unwrap();

        let mut cfg = MaterialYouConfig::default();
        cfg.palette.themed_icons = true;
        cfg.sync.targets = SyncTarget::ALL.to_vec();

        let palette = MaterialYouPalette::from_seed(
            0xFF8F_7FD8,
            ColorStyle::Vibrant,
            true,
            ContrastMode::Standard,
        );

        // 1. Apply all 14 targets and verify <50ms budget!
        let first = sync_all(&palette, &cfg, &dirs, &[], false).unwrap();
        assert!(first.errors.is_empty(), "errors: {:?}", first.errors);
        assert_eq!(first.applied.len(), SyncTarget::ALL.len());
        assert!(
            first.elapsed_ms < 50,
            "sync took {}ms (budget <50ms)",
            first.elapsed_ms
        );

        // Symlink must still be a symlink!
        assert!(
            fs::symlink_metadata(&kitty_link)
                .unwrap()
                .file_type()
                .is_symlink()
        );
        let kitty_text = fs::read_to_string(&real_kitty).unwrap();
        assert!(kitty_text.contains("font_size 13.0"));
        assert!(kitty_text.contains("# BEGIN Denial Material You: v1-"));

        // 2. Second apply with same palette must skip 100% of targets!
        let second = sync_all(&palette, &cfg, &dirs, &[], false).unwrap();
        assert!(second.applied.is_empty());
        assert_eq!(second.skipped.len(), SyncTarget::ALL.len());

        // 3. Rollback must restore exact original user files & delete daemon-owned files!
        let rb = rollback_targets(&dirs, &[]).unwrap();
        assert!(rb.errors.is_empty());
        assert_eq!(rb.restored.len(), SyncTarget::ALL.len());

        assert_eq!(fs::read_to_string(&real_kitty).unwrap(), "font_size 13.0\n");
        let restored_vscode: serde_json::Value =
            serde_json::from_str(&fs::read_to_string(&vscode_settings).unwrap()).unwrap();
        assert_eq!(restored_vscode, serde_json::json!({"editor.fontSize": 14}));
        assert!(
            !dirs
                .config_home
                .join("kitty/denial-material-you.conf")
                .exists()
        );
    }

    #[test]
    fn malformed_json_is_not_clobbered() {
        let tmp = TempDir::new().unwrap();
        let dirs = XdgDirs::from_root(tmp.path());
        let vscode_settings = dirs.config_home.join("Code - OSS/User/settings.json");
        fs::create_dir_all(vscode_settings.parent().unwrap()).unwrap();
        fs::write(&vscode_settings, "{ broken json !!!").unwrap();

        let cfg = MaterialYouConfig::default();
        let palette = MaterialYouPalette::from_seed(
            0xFF67_50A4,
            ColorStyle::TonalSpot,
            true,
            ContrastMode::Standard,
        );
        let res = sync_all(&palette, &cfg, &dirs, &[SyncTarget::Vscode], false).unwrap();
        assert!(res.errors.contains_key("vscode"));
        assert_eq!(
            fs::read_to_string(&vscode_settings).unwrap(),
            "{ broken json !!!"
        );
    }
}
