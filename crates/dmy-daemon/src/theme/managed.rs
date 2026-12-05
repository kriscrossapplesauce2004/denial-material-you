use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

use anyhow::{Context, Result};
use dmy_proto::SyncTarget;
use serde::{Deserialize, Serialize};
use serde_json::Value as JsonValue;
use sha2::{Digest, Sha256};

use crate::config::write_atomic;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CommentStyle {
    Hash,
    Css,
    Lua,
}

impl CommentStyle {
    pub fn begin_prefix(self) -> &'static str {
        match self {
            Self::Hash => "# BEGIN Denial Material You: v1-",
            Self::Css => "/* BEGIN Denial Material You: v1-",
            Self::Lua => "-- BEGIN Denial Material You: v1-",
        }
    }

    pub fn begin_line(self, hash16: &str) -> String {
        match self {
            Self::Hash => format!("# BEGIN Denial Material You: v1-{hash16}"),
            Self::Css => format!("/* BEGIN Denial Material You: v1-{hash16} */"),
            Self::Lua => format!("-- BEGIN Denial Material You: v1-{hash16}"),
        }
    }

    pub fn managed_notice(self) -> &'static str {
        match self {
            Self::Hash => {
                "# Managed by dmy-daemon — run `dmyctl theme rollback` to remove cleanly."
            }
            Self::Css => {
                "/* Managed by dmy-daemon — run `dmyctl theme rollback` to remove cleanly. */"
            }
            Self::Lua => {
                "-- Managed by dmy-daemon — run `dmyctl theme rollback` to remove cleanly."
            }
        }
    }

    pub fn end_line(self) -> &'static str {
        match self {
            Self::Hash => "# END Denial Material You",
            Self::Css => "/* END Denial Material You */",
            Self::Lua => "-- END Denial Material You",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum WriteOutcome {
    Applied,
    Skipped,
}

/// Computes the 16-char lowercase hex prefix of SHA-256(body).
pub fn sha256_16(body: &str) -> String {
    let mut hasher = Sha256::new();
    hasher.update(body.as_bytes());
    let digest = hasher.finalize();
    let mut out = String::with_capacity(16);
    for b in &digest[..8] {
        use std::fmt::Write;
        let _ = write!(&mut out, "{b:02x}");
    }
    out
}

/// Applies or updates a fenced managed block in `path`.
/// Skips writing completely if `v1-<sha256_16>` already matches and `force == false`.
pub fn apply_managed_block(
    path: &Path,
    body: &str,
    style: CommentStyle,
    force: bool,
) -> Result<WriteOutcome> {
    let hash16 = sha256_16(body);
    let begin = style.begin_line(&hash16);
    let notice = style.managed_notice();
    let end = style.end_line();

    let existing = match fs::read_to_string(path) {
        Ok(s) => s,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => String::new(),
        Err(e) => {
            return Err(e).with_context(|| format!("failed reading {}", path.display()));
        }
    };

    if !force && existing.contains(&begin) {
        return Ok(WriteOutcome::Skipped);
    }

    let trimmed_body = body.trim_end_matches('\n');
    let block = format!("{begin}\n{notice}\n{trimmed_body}\n{end}\n");

    let updated = replace_or_append_block(&existing, &block, style);
    write_atomic(path, updated.as_bytes())?;
    Ok(WriteOutcome::Applied)
}

/// Strips any fenced managed block from `path`. Returns `true` if a block was
/// found and removed.
pub fn strip_managed_block(path: &Path, style: CommentStyle) -> Result<bool> {
    let existing = match fs::read_to_string(path) {
        Ok(s) => s,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(false),
        Err(e) => return Err(e).with_context(|| format!("failed reading {}", path.display())),
    };

    let Some(stripped) = remove_block_from_text(&existing, style) else {
        return Ok(false);
    };
    write_atomic(path, stripped.as_bytes())?;
    Ok(true)
}

/// Writes an entire daemon-owned standalone file (like `kitty/denial-material-you.conf`)
/// with a managed header so idempotent hash skips work identically.
pub fn write_managed_file(
    path: &Path,
    body: &str,
    style: CommentStyle,
    force: bool,
) -> Result<WriteOutcome> {
    let hash16 = sha256_16(body);
    let begin = style.begin_line(&hash16);
    if !force
        && let Ok(existing) = fs::read_to_string(path)
        && existing.starts_with(&begin)
    {
        return Ok(WriteOutcome::Skipped);
    }
    let notice = style.managed_notice();
    let end = style.end_line();
    let trimmed_body = body.trim_end_matches('\n');
    let full = format!("{begin}\n{notice}\n{trimmed_body}\n{end}\n");
    write_atomic(path, full.as_bytes())?;
    Ok(WriteOutcome::Applied)
}

fn replace_or_append_block(existing: &str, block: &str, style: CommentStyle) -> String {
    let begin_prefix = style.begin_prefix();
    let end_marker = style.end_line();

    if let Some(start_idx) = existing.find(begin_prefix) {
        let after_start = &existing[start_idx..];
        if let Some(end_rel) = after_start.find(end_marker) {
            let mut end_idx = start_idx + end_rel + end_marker.len();
            if existing[end_idx..].starts_with('\n') {
                end_idx += 1;
            }
            let mut out = String::with_capacity(existing.len() + block.len());
            out.push_str(&existing[..start_idx]);
            out.push_str(block);
            out.push_str(&existing[end_idx..]);
            return out;
        }
    }

    if existing.is_empty() {
        return block.to_string();
    }
    let mut out = existing.to_string();
    if !out.ends_with('\n') {
        out.push('\n');
    }
    if !out.ends_with("\n\n") {
        out.push('\n');
    }
    out.push_str(block);
    out
}

fn remove_block_from_text(existing: &str, style: CommentStyle) -> Option<String> {
    let begin_prefix = style.begin_prefix();
    let end_marker = style.end_line();
    let start_idx = existing.find(begin_prefix)?;
    let after_start = &existing[start_idx..];
    let end_rel = after_start.find(end_marker)?;
    let mut end_idx = start_idx + end_rel + end_marker.len();
    if existing[end_idx..].starts_with('\n') {
        end_idx += 1;
    }

    let before = existing[..start_idx].trim_end_matches('\n');
    let after = existing[end_idx..].trim_start_matches('\n');

    let mut out = String::new();
    if !before.is_empty() {
        out.push_str(before);
        out.push('\n');
    }
    if !after.is_empty() {
        if !out.is_empty() {
            out.push('\n');
        }
        out.push_str(after);
    }
    Some(out)
}

/// Surgical JSON key patcher (used for VS Code `settings.json` and Denial
/// `settings.json`). Records original values in `LedgerJsonBackup` on first
/// touch and skips write when unchanged.
pub fn patch_json_keys(
    path: &Path,
    patches: &BTreeMap<String, JsonValue>,
    force: bool,
) -> Result<(WriteOutcome, BTreeMap<String, Option<JsonValue>>)> {
    let mut root_map: serde_json::Map<String, JsonValue> = match fs::read_to_string(path) {
        Ok(raw) => {
            if raw.trim().is_empty() {
                serde_json::Map::new()
            } else {
                match serde_json::from_str::<JsonValue>(&raw) {
                    Ok(JsonValue::Object(m)) => m,
                    _ => {
                        // Malformed or non-object JSON: refuse to clobber!
                        anyhow::bail!(
                            "refusing to patch malformed or non-object JSON at {}",
                            path.display()
                        );
                    }
                }
            }
        }
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => serde_json::Map::new(),
        Err(e) => return Err(e).with_context(|| format!("failed reading {}", path.display())),
    };

    let mut originals = BTreeMap::new();
    let mut changed = false;
    for (k, v) in patches {
        let prev = root_map.get(k).cloned();
        if prev.as_ref() != Some(v) {
            changed = true;
        }
        originals.insert(k.clone(), prev);
        root_map.insert(k.clone(), v.clone());
    }

    if !changed && !force {
        return Ok((WriteOutcome::Skipped, originals));
    }

    let rendered = format!(
        "{}\n",
        serde_json::to_string_pretty(&JsonValue::Object(root_map))?
    );
    write_atomic(path, rendered.as_bytes())?;
    Ok((WriteOutcome::Applied, originals))
}

/// Restores previously snapshotted JSON keys during rollback.
pub fn restore_json_keys(
    path: &Path,
    originals: &BTreeMap<String, Option<JsonValue>>,
) -> Result<()> {
    let raw = match fs::read_to_string(path) {
        Ok(s) => s,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(()),
        Err(e) => return Err(e).with_context(|| format!("failed reading {}", path.display())),
    };
    let Ok(JsonValue::Object(mut map)) = serde_json::from_str::<JsonValue>(&raw) else {
        return Ok(());
    };
    for (k, orig) in originals {
        match orig {
            Some(val) => {
                map.insert(k.clone(), val.clone());
            }
            None => {
                map.remove(k);
            }
        }
    }
    let rendered = format!(
        "{}\n",
        serde_json::to_string_pretty(&JsonValue::Object(map))?
    );
    write_atomic(path, rendered.as_bytes())
}

/// Backup & rollback ledger stored at `$XDG_STATE_HOME/denial-material-you/theme-ledger.json`.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct ThemeLedger {
    pub entries: BTreeMap<String, Vec<LedgerEntry>>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum LedgerEntry {
    ManagedBlock {
        path: PathBuf,
        comment_style: String,
        existed_before: bool,
    },
    OwnedFile {
        path: PathBuf,
    },
    JsonPatch {
        path: PathBuf,
        existed_before: bool,
        original_keys: BTreeMap<String, Option<JsonValue>>,
    },
}

impl ThemeLedger {
    pub fn load(path: &Path) -> Self {
        fs::read_to_string(path)
            .ok()
            .and_then(|s| serde_json::from_str(&s).ok())
            .unwrap_or_default()
    }

    pub fn save(&self, path: &Path) -> Result<()> {
        let json = format!("{}\n", serde_json::to_string_pretty(self)?);
        write_atomic(path, json.as_bytes())
    }

    pub fn record_managed_block(
        &mut self,
        target: SyncTarget,
        path: PathBuf,
        style: CommentStyle,
        existed_before: bool,
    ) {
        let list = self.entries.entry(target.as_str().to_string()).or_default();
        if list
            .iter()
            .any(|e| matches!(e, LedgerEntry::ManagedBlock { path: p, .. } if p == &path))
        {
            return;
        }
        let comment_style = match style {
            CommentStyle::Hash => "hash",
            CommentStyle::Css => "css",
            CommentStyle::Lua => "lua",
        }
        .to_string();
        list.push(LedgerEntry::ManagedBlock {
            path,
            comment_style,
            existed_before,
        });
    }

    pub fn record_owned_file(&mut self, target: SyncTarget, path: PathBuf) {
        let list = self.entries.entry(target.as_str().to_string()).or_default();
        if list
            .iter()
            .any(|e| matches!(e, LedgerEntry::OwnedFile { path: p } if p == &path))
        {
            return;
        }
        list.push(LedgerEntry::OwnedFile { path });
    }

    pub fn record_json_patch(
        &mut self,
        target: SyncTarget,
        path: PathBuf,
        existed_before: bool,
        original_keys: BTreeMap<String, Option<JsonValue>>,
    ) {
        let list = self.entries.entry(target.as_str().to_string()).or_default();
        if list
            .iter()
            .any(|e| matches!(e, LedgerEntry::JsonPatch { path: p, .. } if p == &path))
        {
            // Preserve the very first pre-DMY snapshot!
            return;
        }
        list.push(LedgerEntry::JsonPatch {
            path,
            existed_before,
            original_keys,
        });
    }

    /// Rolls back a single target and removes it from the ledger.
    pub fn rollback_target(&mut self, target: SyncTarget) -> Result<bool> {
        let Some(entries) = self.entries.remove(target.as_str()) else {
            return Ok(false);
        };
        for entry in entries {
            match entry {
                LedgerEntry::ManagedBlock {
                    path,
                    comment_style,
                    existed_before,
                } => {
                    let style = match comment_style.as_str() {
                        "css" => CommentStyle::Css,
                        "lua" => CommentStyle::Lua,
                        _ => CommentStyle::Hash,
                    };
                    let _ = strip_managed_block(&path, style)?;
                    if !existed_before
                        && let Ok(content) = fs::read_to_string(&path)
                        && content.trim().is_empty()
                    {
                        let _ = fs::remove_file(&path);
                    }
                }
                LedgerEntry::OwnedFile { path } => {
                    if path.exists() {
                        let _ = fs::remove_file(&path);
                    }
                }
                LedgerEntry::JsonPatch {
                    path,
                    existed_before,
                    original_keys,
                } => {
                    if !existed_before {
                        let _ = fs::remove_file(&path);
                    } else {
                        restore_json_keys(&path, &original_keys)?;
                    }
                }
            }
        }
        Ok(true)
    }
}
