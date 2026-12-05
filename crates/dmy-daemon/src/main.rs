use anyhow::Result;
use dmy_daemon::{
    ipc::{DaemonState, run_server},
    paths::XdgDirs,
};
use tracing::info;
use tracing_subscriber::EnvFilter;

#[tokio::main]
async fn main() -> Result<()> {
    tracing_subscriber::fmt()
        .with_env_filter(
            EnvFilter::try_from_default_env().unwrap_or_else(|_| EnvFilter::new("info")),
        )
        .init();

    let dirs = XdgDirs::from_env();
    let state = DaemonState::new(dirs)?;
    info!(
        socket = %state.dirs.socket_path().display(),
        config = %state.dirs.config_file().display(),
        "starting dmy-daemon"
    );

    let shutdown = async {
        let _ = tokio::signal::ctrl_c().await;
        info!("received shutdown signal, stopping dmy-daemon");
    };

    run_server(state, shutdown).await
}
