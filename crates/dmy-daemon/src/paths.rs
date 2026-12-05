use std::path::{Path, PathBuf};

use dmy_proto::ipc::{DEFAULT_SHM_DIR_NAME, DEFAULT_SOCKET_NAME};

/// Resolved XDG directories for `dmy-daemon`. Tests construct this via
/// [`XdgDirs::from_root`] pointing at a `TempDir` so real user directories are
/// never touched.
#[derive(Debug, Clone)]
pub struct XdgDirs {
    pub config_home: PathBuf,
    pub data_home: PathBuf,
    pub state_home: PathBuf,
    pub runtime_dir: PathBuf,
    pub home_dir: PathBuf,
    /// When `true`, live session side-effects (D-Bus signals, `SIGUSR1`,
    /// `/dev/pts/*` writes, `nvim` RPC sockets) are skipped.
    pub dry_run_signals: bool,
}

impl XdgDirs {
    pub fn from_env() -> Self {
        let home_dir = std::env::var_os("HOME")
            .map(PathBuf::from)
            .unwrap_or_else(|| PathBuf::from("/tmp"));
        let config_home =
            env_abs_path("XDG_CONFIG_HOME").unwrap_or_else(|| home_dir.join(".config"));
        let data_home =
            env_abs_path("XDG_DATA_HOME").unwrap_or_else(|| home_dir.join(".local/share"));
        let state_home =
            env_abs_path("XDG_STATE_HOME").unwrap_or_else(|| home_dir.join(".local/state"));
        let runtime_dir = env_abs_path("XDG_RUNTIME_DIR")
            .unwrap_or_else(|| PathBuf::from(format!("/run/user/{}", current_uid())));
        Self {
            config_home,
            data_home,
            state_home,
            runtime_dir,
            home_dir,
            dry_run_signals: false,
        }
    }

    /// Creates an isolated XDG directory layout rooted inside `root` (e.g. a
    /// `TempDir`) with `dry_run_signals = true`.
    pub fn from_root(root: &Path) -> Self {
        Self {
            config_home: root.join("config"),
            data_home: root.join("data"),
            state_home: root.join("state"),
            runtime_dir: root.join("runtime"),
            home_dir: root.join("home"),
            dry_run_signals: true,
        }
    }

    pub fn config_file(&self) -> PathBuf {
        self.config_home.join("denial/material-you.toml")
    }

    pub fn legacy_json_file(&self) -> PathBuf {
        self.config_home
            .join("denial/plugins/denial_material_you.json")
    }

    pub fn socket_path(&self) -> PathBuf {
        self.runtime_dir.join(DEFAULT_SOCKET_NAME)
    }

    pub fn shm_dir(&self) -> PathBuf {
        self.runtime_dir.join(DEFAULT_SHM_DIR_NAME)
    }

    pub fn theme_ledger_path(&self) -> PathBuf {
        self.state_home
            .join("denial-material-you/theme-ledger.json")
    }

    pub fn clips_dir(&self) -> PathBuf {
        self.data_home.join("denial-material-you/clips")
    }

    pub fn clips_db_path(&self) -> PathBuf {
        self.data_home.join("denial-material-you/clips.sqlite3")
    }

    pub fn files_db_path(&self) -> PathBuf {
        self.data_home.join("denial-material-you/files.sqlite3")
    }

    pub fn depth_cache_dir(&self) -> PathBuf {
        self.state_home.join("denial-material-you/depth")
    }

    pub fn calendars_dir(&self) -> PathBuf {
        self.data_home.join("calendars")
    }
}

fn env_abs_path(var: &str) -> Option<PathBuf> {
    let val = std::env::var_os(var)?;
    let path = PathBuf::from(val);
    if path.is_absolute() { Some(path) } else { None }
}

pub fn current_uid() -> u32 {
    // SAFETY: `getuid` has no preconditions and always succeeds.
    unsafe { libc::getuid() }
}
