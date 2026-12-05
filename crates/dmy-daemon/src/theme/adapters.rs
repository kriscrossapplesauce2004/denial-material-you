use std::collections::BTreeMap;
use std::fs;
use std::io::Write;
use std::os::unix::fs::OpenOptionsExt;
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::process::Command;

use anyhow::Result;
use dmy_color::MaterialYouPalette;
use dmy_proto::{SyncTarget, config::format_hex_rgb};
use serde_json::json;

use crate::paths::{XdgDirs, current_uid};
use crate::theme::managed::{
    CommentStyle, ThemeLedger, WriteOutcome, apply_managed_block, patch_json_keys,
    write_managed_file,
};

fn hex(argb: u32) -> String {
    format_hex_rgb(argb)
}

fn hex_bare(argb: u32) -> String {
    format!("{:06x}", argb & 0x00FF_FFFF)
}

fn rgb_triplet(argb: u32) -> String {
    format!(
        "{},{},{}",
        (argb >> 16) & 0xFF,
        (argb >> 8) & 0xFF,
        argb & 0xFF
    )
}

fn rgb_norm(argb: u32) -> (f64, f64, f64) {
    (
        ((argb >> 16) & 0xFF) as f64 / 255.0,
        ((argb >> 8) & 0xFF) as f64 / 255.0,
        (argb & 0xFF) as f64 / 255.0,
    )
}

/// Applies a single Chameleon sync target (§4.3).
pub fn apply_target(
    target: SyncTarget,
    palette: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
) -> Result<WriteOutcome> {
    match target {
        SyncTarget::Denial => apply_denial(palette, dirs, ledger, force),
        SyncTarget::Portal => apply_portal(palette, dirs, ledger, force),
        SyncTarget::Gtk4 => apply_gtk(palette, dirs, ledger, force, true),
        SyncTarget::Gtk3 => apply_gtk(palette, dirs, ledger, force, false),
        SyncTarget::Qt => apply_qt(palette, dirs, ledger, force),
        SyncTarget::Kitty => apply_kitty(palette, dirs, ledger, force),
        SyncTarget::Foot => apply_foot(palette, dirs, ledger, force),
        SyncTarget::Ghostty => apply_ghostty(palette, dirs, ledger, force),
        SyncTarget::Alacritty => apply_alacritty(palette, dirs, ledger, force),
        SyncTarget::Vscode => apply_vscode(palette, dirs, ledger, force),
        SyncTarget::Neovim => apply_neovim(palette, dirs, ledger, force),
        SyncTarget::Firefox => apply_firefox(palette, dirs, ledger, force),
        SyncTarget::Vesktop => apply_vesktop(palette, dirs, ledger, force),
        SyncTarget::Icons => apply_icons(palette, dirs, ledger, force),
    }
}

fn apply_denial(
    p: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
) -> Result<WriteOutcome> {
    let path = dirs.config_home.join("denial/settings.json");
    let existed = path.exists();
    let mut patches = BTreeMap::new();
    patches.insert("accentColor".to_string(), json!(hex(p.primary)));
    patches.insert(
        "colorScheme".to_string(),
        json!(if p.dark { "dark" } else { "light" }),
    );
    let (outcome, originals) = patch_json_keys(&path, &patches, force)?;
    ledger.record_json_patch(SyncTarget::Denial, path, existed, originals);
    Ok(outcome)
}

fn apply_portal(
    p: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
) -> Result<WriteOutcome> {
    let (r, g, b) = rgb_norm(p.primary);
    let color_scheme: u32 = if p.dark { 1 } else { 2 };
    let path = dirs
        .state_home
        .join("denial-material-you/portal-appearance.json");
    let body = serde_json::to_string_pretty(&json!({
        "org.freedesktop.appearance": {
            "color-scheme": color_scheme,
            "accent-color": [r, g, b],
        }
    }))?;
    let outcome = write_managed_file(&path, &body, CommentStyle::Hash, force)?;
    ledger.record_owned_file(SyncTarget::Portal, path);

    if outcome == WriteOutcome::Applied && !dirs.dry_run_signals {
        // Best-effort non-blocking notification over session D-Bus if available.
        let _ = Command::new("dbus-send")
            .args([
                "--session",
                "--type=signal",
                "/org/freedesktop/portal/desktop",
                "org.freedesktop.impl.portal.Settings.SettingChanged",
                "string:org.freedesktop.appearance",
                "string:color-scheme",
                &format!("variant:uint32:{color_scheme}"),
            ])
            .spawn();
    }
    Ok(outcome)
}

fn apply_gtk(
    p: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
    is_gtk4: bool,
) -> Result<WriteOutcome> {
    let (target, rel) = if is_gtk4 {
        (SyncTarget::Gtk4, "gtk-4.0/gtk.css")
    } else {
        (SyncTarget::Gtk3, "gtk-3.0/gtk.css")
    };
    let path = dirs.config_home.join(rel);
    let existed = path.exists();
    let css = format!(
        "@define-color accent_bg_color {};\n\
         @define-color accent_fg_color {};\n\
         @define-color accent_color {};\n\
         @define-color destructive_bg_color {};\n\
         @define-color destructive_fg_color {};\n\
         @define-color window_bg_color {};\n\
         @define-color window_fg_color {};\n\
         @define-color view_bg_color {};\n\
         @define-color view_fg_color {};\n\
         @define-color headerbar_bg_color {};\n\
         @define-color headerbar_fg_color {};\n\
         @define-color card_bg_color {};\n\
         @define-color card_fg_color {};\n\
         @define-color popover_bg_color {};\n\
         @define-color popover_fg_color {};\n\
         @define-color dialog_bg_color {};\n\
         @define-color dialog_fg_color {};\n",
        hex(p.primary),
        hex(p.on_primary),
        hex(p.primary),
        hex(p.error),
        hex(p.on_error),
        hex(p.obsidian.window_bg),
        hex(p.on_surface),
        hex(p.obsidian.view_bg),
        hex(p.on_surface),
        hex(p.obsidian.headerbar_bg),
        hex(p.on_surface),
        hex(p.obsidian.card_bg),
        hex(p.on_surface),
        hex(p.obsidian.popover_bg),
        hex(p.on_surface),
        hex(p.obsidian.popover_bg),
        hex(p.on_surface),
    );
    let outcome = apply_managed_block(&path, &css, CommentStyle::Css, force)?;
    ledger.record_managed_block(target, path, CommentStyle::Css, existed);

    if outcome == WriteOutcome::Applied && !dirs.dry_run_signals {
        let scheme = if p.dark {
            "prefer-dark"
        } else {
            "prefer-light"
        };
        let _ = Command::new("gsettings")
            .args(["set", "org.gnome.desktop.interface", "color-scheme", scheme])
            .spawn();
    }
    Ok(outcome)
}

fn apply_qt(
    p: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
) -> Result<WriteOutcome> {
    let kde_path = dirs.config_home.join("kdeglobals");
    let existed = kde_path.exists();
    let kde_block = format!(
        "[Colors:Window]\n\
         BackgroundNormal={}\n\
         BackgroundAlternate={}\n\
         ForegroundNormal={}\n\
         ForegroundInactive={}\n\
         DecorationFocus={}\n\
         DecorationHover={}\n\n\
         [Colors:View]\n\
         BackgroundNormal={}\n\
         BackgroundAlternate={}\n\
         ForegroundNormal={}\n\
         DecorationFocus={}\n\n\
         [Colors:Button]\n\
         BackgroundNormal={}\n\
         ForegroundNormal={}\n\
         DecorationFocus={}\n\n\
         [Colors:Selection]\n\
         BackgroundNormal={}\n\
         ForegroundNormal={}\n",
        rgb_triplet(p.obsidian.window_bg),
        rgb_triplet(p.obsidian.card_bg),
        rgb_triplet(p.on_surface),
        rgb_triplet(p.on_surface_variant),
        rgb_triplet(p.primary),
        rgb_triplet(p.tertiary),
        rgb_triplet(p.obsidian.view_bg),
        rgb_triplet(p.obsidian.card_bg),
        rgb_triplet(p.on_surface),
        rgb_triplet(p.primary),
        rgb_triplet(p.obsidian.card_bg),
        rgb_triplet(p.on_surface),
        rgb_triplet(p.primary),
        rgb_triplet(p.primary),
        rgb_triplet(p.on_primary),
    );
    let out1 = apply_managed_block(&kde_path, &kde_block, CommentStyle::Hash, force)?;
    ledger.record_managed_block(SyncTarget::Qt, kde_path, CommentStyle::Hash, existed);

    let qt6ct_path = dirs.config_home.join("qt6ct/colors/DenialMaterialYou.conf");
    let qt6ct_body = format!(
        "[ColorScheme]\n\
         active_colors={fg}, {btn}, {light}, {midlight}, {dark}, {mid}, {fg}, {bright}, {fg}, {base}, {win}, {shadow}, {hi}, {on_hi}, {link}, {vis}, {alt}, {fg}, {tip_bg}, {tip_fg}, {placeholder}\n\
         disabled_colors={muted}, {btn}, {light}, {midlight}, {dark}, {mid}, {muted}, {bright}, {muted}, {base}, {win}, {shadow}, {hi}, {on_hi}, {link}, {vis}, {alt}, {muted}, {tip_bg}, {tip_fg}, {placeholder}\n\
         inactive_colors={fg}, {btn}, {light}, {midlight}, {dark}, {mid}, {fg}, {bright}, {fg}, {base}, {win}, {shadow}, {hi}, {on_hi}, {link}, {vis}, {alt}, {fg}, {tip_bg}, {tip_fg}, {placeholder}\n",
        fg = hex(p.on_surface),
        muted = hex(p.on_surface_variant),
        btn = hex(p.obsidian.card_bg),
        light = hex(p.surface_bright),
        midlight = hex(p.surface_container_high),
        dark = hex(p.surface_dim),
        mid = hex(p.outline_variant),
        bright = hex(p.on_primary),
        base = hex(p.obsidian.view_bg),
        win = hex(p.obsidian.window_bg),
        shadow = hex(p.shadow),
        hi = hex(p.primary),
        on_hi = hex(p.on_primary),
        link = hex(p.primary),
        vis = hex(p.tertiary),
        alt = hex(p.obsidian.headerbar_bg),
        tip_bg = hex(p.obsidian.popover_bg),
        tip_fg = hex(p.on_surface),
        placeholder = hex(p.outline),
    );
    let out2 = write_managed_file(&qt6ct_path, &qt6ct_body, CommentStyle::Hash, force)?;
    ledger.record_owned_file(SyncTarget::Qt, qt6ct_path);

    let combined = combine_outcomes(out1, out2);
    if combined == WriteOutcome::Applied && !dirs.dry_run_signals {
        let _ = Command::new("dbus-send")
            .args([
                "--session",
                "--type=signal",
                "/KGlobalSettings",
                "org.kde.KGlobalSettings.notifyChange",
                "int32:0",
                "int32:0",
            ])
            .spawn();
    }
    Ok(combined)
}

fn apply_kitty(
    p: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
) -> Result<WriteOutcome> {
    let theme_path = dirs.config_home.join("kitty/denial-material-you.conf");
    let mut body = format!(
        "foreground {}\n\
         background {}\n\
         background_opacity 0.90\n\
         cursor {}\n\
         cursor_text_color {}\n\
         selection_foreground {}\n\
         selection_background {}\n\
         active_tab_foreground {}\n\
         active_tab_background {}\n\
         inactive_tab_foreground {}\n\
         inactive_tab_background {}\n\
         url_color {}\n",
        hex(p.on_surface),
        hex(p.obsidian.window_bg),
        hex(p.primary),
        hex(p.on_primary),
        hex(p.on_primary_container),
        hex(p.primary_container),
        hex(p.on_primary),
        hex(p.primary),
        hex(p.on_surface_variant),
        hex(p.obsidian.headerbar_bg),
        hex(p.tertiary),
    );
    for (idx, c) in p.ansi_16.iter().enumerate() {
        body.push_str(&format!("color{idx} {}\n", hex(*c)));
    }
    let out1 = write_managed_file(&theme_path, &body, CommentStyle::Hash, force)?;
    ledger.record_owned_file(SyncTarget::Kitty, theme_path);

    let conf_path = dirs.config_home.join("kitty/kitty.conf");
    let existed = conf_path.exists();
    let out2 = apply_managed_block(
        &conf_path,
        "include denial-material-you.conf",
        CommentStyle::Hash,
        force,
    )?;
    ledger.record_managed_block(SyncTarget::Kitty, conf_path, CommentStyle::Hash, existed);

    let combined = combine_outcomes(out1, out2);
    if combined == WriteOutcome::Applied && !dirs.dry_run_signals {
        signal_owned_processes("kitty", libc::SIGUSR1);
    }
    Ok(combined)
}

fn apply_foot(
    p: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
) -> Result<WriteOutcome> {
    let theme_path = dirs.config_home.join("foot/denial-material-you.ini");
    let mut body = format!(
        "[colors]\n\
         alpha=0.90\n\
         foreground={}\n\
         background={}\n\
         selection-foreground={}\n\
         selection-background={}\n\
         urls={}\n",
        hex_bare(p.on_surface),
        hex_bare(p.obsidian.window_bg),
        hex_bare(p.on_primary_container),
        hex_bare(p.primary_container),
        hex_bare(p.tertiary),
    );
    for (idx, c) in p.ansi_16[..8].iter().enumerate() {
        body.push_str(&format!("regular{idx}={}\n", hex_bare(*c)));
    }
    for (idx, c) in p.ansi_16[8..16].iter().enumerate() {
        body.push_str(&format!("bright{idx}={}\n", hex_bare(*c)));
    }
    let out1 = write_managed_file(&theme_path, &body, CommentStyle::Hash, force)?;
    ledger.record_owned_file(SyncTarget::Foot, theme_path);

    let conf_path = dirs.config_home.join("foot/foot.ini");
    let existed = conf_path.exists();
    let out2 = apply_managed_block(
        &conf_path,
        "include=denial-material-you.ini",
        CommentStyle::Hash,
        force,
    )?;
    ledger.record_managed_block(SyncTarget::Foot, conf_path, CommentStyle::Hash, existed);

    let combined = combine_outcomes(out1, out2);
    if combined == WriteOutcome::Applied && !dirs.dry_run_signals {
        broadcast_osc_to_foot_ptys(p);
    }
    Ok(combined)
}

fn apply_ghostty(
    p: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
) -> Result<WriteOutcome> {
    let theme_path = dirs.config_home.join("ghostty/themes/denial-material-you");
    let mut body = format!(
        "background = {}\n\
         foreground = {}\n\
         cursor-color = {}\n\
         cursor-text = {}\n\
         selection-background = {}\n\
         selection-foreground = {}\n",
        hex(p.obsidian.window_bg),
        hex(p.on_surface),
        hex(p.primary),
        hex(p.on_primary),
        hex(p.primary_container),
        hex(p.on_primary_container),
    );
    for (idx, c) in p.ansi_16.iter().enumerate() {
        body.push_str(&format!("palette = {idx}={}\n", hex(*c)));
    }
    let out1 = write_managed_file(&theme_path, &body, CommentStyle::Hash, force)?;
    ledger.record_owned_file(SyncTarget::Ghostty, theme_path);

    let conf_path = dirs.config_home.join("ghostty/config");
    let existed = conf_path.exists();
    let out2 = apply_managed_block(
        &conf_path,
        "theme = denial-material-you",
        CommentStyle::Hash,
        force,
    )?;
    ledger.record_managed_block(SyncTarget::Ghostty, conf_path, CommentStyle::Hash, existed);

    Ok(combine_outcomes(out1, out2))
}

fn apply_alacritty(
    p: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
) -> Result<WriteOutcome> {
    let theme_path = dirs.config_home.join("alacritty/denial-material-you.toml");
    let body = format!(
        "[colors.primary]\n\
         background = \"{}\"\n\
         foreground = \"{}\"\n\n\
         [colors.cursor]\n\
         text = \"{}\"\n\
         cursor = \"{}\"\n\n\
         [colors.selection]\n\
         text = \"{}\"\n\
         background = \"{}\"\n\n\
         [colors.normal]\n\
         black = \"{}\"\n\
         red = \"{}\"\n\
         green = \"{}\"\n\
         yellow = \"{}\"\n\
         blue = \"{}\"\n\
         magenta = \"{}\"\n\
         cyan = \"{}\"\n\
         white = \"{}\"\n\n\
         [colors.bright]\n\
         black = \"{}\"\n\
         red = \"{}\"\n\
         green = \"{}\"\n\
         yellow = \"{}\"\n\
         blue = \"{}\"\n\
         magenta = \"{}\"\n\
         cyan = \"{}\"\n\
         white = \"{}\"\n",
        hex(p.obsidian.window_bg),
        hex(p.on_surface),
        hex(p.on_primary),
        hex(p.primary),
        hex(p.on_primary_container),
        hex(p.primary_container),
        hex(p.ansi_16[0]),
        hex(p.ansi_16[1]),
        hex(p.ansi_16[2]),
        hex(p.ansi_16[3]),
        hex(p.ansi_16[4]),
        hex(p.ansi_16[5]),
        hex(p.ansi_16[6]),
        hex(p.ansi_16[7]),
        hex(p.ansi_16[8]),
        hex(p.ansi_16[9]),
        hex(p.ansi_16[10]),
        hex(p.ansi_16[11]),
        hex(p.ansi_16[12]),
        hex(p.ansi_16[13]),
        hex(p.ansi_16[14]),
        hex(p.ansi_16[15]),
    );
    let out1 = write_managed_file(&theme_path, &body, CommentStyle::Hash, force)?;
    ledger.record_owned_file(SyncTarget::Alacritty, theme_path);

    let conf_path = dirs.config_home.join("alacritty/alacritty.toml");
    let existed = conf_path.exists();
    let out2 = apply_managed_block(
        &conf_path,
        "[general]\nimport = [\"denial-material-you.toml\"]\nlive_config_reload = true",
        CommentStyle::Hash,
        force,
    )?;
    ledger.record_managed_block(
        SyncTarget::Alacritty,
        conf_path,
        CommentStyle::Hash,
        existed,
    );

    Ok(combine_outcomes(out1, out2))
}

fn apply_vscode(
    p: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
) -> Result<WriteOutcome> {
    let mut patches = BTreeMap::new();
    patches.insert(
        "workbench.colorCustomizations".to_string(),
        json!({
            "editor.background": hex(p.obsidian.view_bg),
            "editor.foreground": hex(p.on_surface),
            "editor.selectionBackground": format!("{}55", hex(p.primary)),
            "editorCursor.foreground": hex(p.primary),
            "activityBar.background": hex(p.obsidian.window_bg),
            "activityBar.foreground": hex(p.primary),
            "activityBarBadge.background": hex(p.primary),
            "activityBarBadge.foreground": hex(p.on_primary),
            "sideBar.background": hex(p.obsidian.window_bg),
            "sideBar.foreground": hex(p.on_surface),
            "statusBar.background": hex(p.obsidian.headerbar_bg),
            "statusBar.foreground": hex(p.on_surface),
            "titleBar.activeBackground": hex(p.obsidian.headerbar_bg),
            "titleBar.activeForeground": hex(p.on_surface),
            "tab.activeBackground": hex(p.obsidian.card_bg),
            "tab.activeForeground": hex(p.on_surface),
            "tab.activeBorderTop": hex(p.primary),
            "focusBorder": hex(p.primary),
        }),
    );
    patches.insert(
        "editor.tokenColorCustomizations".to_string(),
        json!({
            "comments": hex(p.on_surface_variant),
            "keywords": hex(p.primary),
            "strings": hex(p.ansi_16[2]),
            "functions": hex(p.ansi_16[4]),
            "types": hex(p.tertiary),
            "numbers": hex(p.ansi_16[3]),
        }),
    );

    let candidates = [
        dirs.config_home.join("Code - OSS/User/settings.json"),
        dirs.config_home.join("Code/User/settings.json"),
    ];
    let mut overall = WriteOutcome::Skipped;
    let mut touched_any = false;
    for path in &candidates {
        if path.exists() || path.parent().is_some_and(|parent| parent.exists()) {
            touched_any = true;
            let existed = path.exists();
            let (out, originals) = patch_json_keys(path, &patches, force)?;
            ledger.record_json_patch(SyncTarget::Vscode, path.clone(), existed, originals);
            overall = combine_outcomes(overall, out);
        }
    }
    // Always materialize Code - OSS settings if neither directory exists yet.
    if !touched_any {
        let path = candidates[0].clone();
        let existed = path.exists();
        let (out, originals) = patch_json_keys(&path, &patches, force)?;
        ledger.record_json_patch(SyncTarget::Vscode, path, existed, originals);
        overall = combine_outcomes(overall, out);
    }
    Ok(overall)
}

fn apply_neovim(
    p: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
) -> Result<WriteOutcome> {
    let path = dirs.data_home.join("denial-material-you/nvim/palette.lua");
    let mut body = format!(
        "return {{\n\
         \tdark = {},\n\
         \tseed = \"{}\",\n\
         \tprimary = \"{}\",\n\
         \ton_primary = \"{}\",\n\
         \tsecondary = \"{}\",\n\
         \ttertiary = \"{}\",\n\
         \terror = \"{}\",\n\
         \tbg = \"{}\",\n\
         \tbg_alt = \"{}\",\n\
         \tfg = \"{}\",\n\
         \tfg_muted = \"{}\",\n\
         \toutline = \"{}\",\n\
         \tansi = {{\n",
        p.dark,
        hex(p.seed_argb),
        hex(p.primary),
        hex(p.on_primary),
        hex(p.secondary),
        hex(p.tertiary),
        hex(p.error),
        hex(p.obsidian.view_bg),
        hex(p.obsidian.card_bg),
        hex(p.on_surface),
        hex(p.on_surface_variant),
        hex(p.outline),
    );
    for (idx, c) in p.ansi_16.iter().enumerate() {
        body.push_str(&format!("\t\t[{idx}] = \"{}\",\n", hex(*c)));
    }
    body.push_str("\t},\n}\n");

    let outcome = write_managed_file(&path, &body, CommentStyle::Lua, force)?;
    ledger.record_owned_file(SyncTarget::Neovim, path);

    if outcome == WriteOutcome::Applied && !dirs.dry_run_signals {
        broadcast_neovim_rpc(&dirs.runtime_dir);
    }
    Ok(outcome)
}

fn apply_firefox(
    p: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
) -> Result<WriteOutcome> {
    let path = dirs
        .data_home
        .join("denial-material-you/browser-theme.json");
    let body = serde_json::to_string_pretty(&json!({
        "dark": p.dark,
        "colors": {
            "frame": hex(p.obsidian.window_bg),
            "tab_background_text": hex(p.on_surface),
            "toolbar": hex(p.obsidian.headerbar_bg),
            "toolbar_text": hex(p.on_surface),
            "toolbar_field": hex(p.obsidian.view_bg),
            "toolbar_field_text": hex(p.on_surface),
            "toolbar_field_border_focus": hex(p.primary),
            "tab_line": hex(p.primary),
            "popup": hex(p.obsidian.popover_bg),
            "popup_text": hex(p.on_surface),
            "button_background_hover": hex(p.primary_container),
        }
    }))?;
    let outcome = write_managed_file(&path, &body, CommentStyle::Hash, force)?;
    ledger.record_owned_file(SyncTarget::Firefox, path);
    Ok(outcome)
}

fn apply_vesktop(
    p: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
) -> Result<WriteOutcome> {
    let path = dirs.config_home.join("vesktop/settings/quickCss.css");
    let existed = path.exists();
    let css = format!(
        ":root {{\n\
         \t--brand-experiment: {};\n\
         \t--brand-500: {};\n\
         \t--background-primary: {};\n\
         \t--background-secondary: {};\n\
         \t--background-tertiary: {};\n\
         \t--background-floating: {};\n\
         \t--text-normal: {};\n\
         \t--text-muted: {};\n\
         }}\n",
        hex(p.primary),
        hex(p.primary),
        hex(p.obsidian.view_bg),
        hex(p.obsidian.window_bg),
        hex(p.obsidian.headerbar_bg),
        hex(p.obsidian.popover_bg),
        hex(p.on_surface),
        hex(p.on_surface_variant),
    );
    let outcome = apply_managed_block(&path, &css, CommentStyle::Css, force)?;
    ledger.record_managed_block(SyncTarget::Vesktop, path, CommentStyle::Css, existed);
    Ok(outcome)
}

fn apply_icons(
    p: &MaterialYouPalette,
    dirs: &XdgDirs,
    ledger: &mut ThemeLedger,
    force: bool,
) -> Result<WriteOutcome> {
    let base = dirs.data_home.join("icons/denial-material-you");
    let index_path = base.join("index.theme");
    let index_body = "[Icon Theme]\n\
                      Name=Denial Material You\n\
                      Comment=Dynamic symbolic accent overrides managed by dmy-daemon\n\
                      Inherits=Papirus-Dark,Adwaita,hicolor\n\
                      Directories=scalable/status\n\n\
                      [scalable/status]\n\
                      Size=24\n\
                      Type=Scalable\n";
    let out1 = write_managed_file(&index_path, index_body, CommentStyle::Hash, force)?;
    ledger.record_owned_file(SyncTarget::Icons, index_path);

    let css_path = base.join("symbolic-accent.css");
    let css_body = format!(
        ".ColorScheme-Text {{ color: {}; }}\n\
         .ColorScheme-Highlight {{ color: {}; }}\n\
         .ColorScheme-Accent {{ color: {}; }}\n\
         .ColorScheme-Background {{ color: {}; }}\n",
        hex(p.on_surface),
        hex(p.primary),
        hex(p.secondary_container),
        hex(p.obsidian.window_bg),
    );
    let out2 = write_managed_file(&css_path, &css_body, CommentStyle::Css, force)?;
    ledger.record_owned_file(SyncTarget::Icons, css_path);

    Ok(combine_outcomes(out1, out2))
}

fn combine_outcomes(a: WriteOutcome, b: WriteOutcome) -> WriteOutcome {
    if a == WriteOutcome::Applied || b == WriteOutcome::Applied {
        WriteOutcome::Applied
    } else {
        WriteOutcome::Skipped
    }
}

/// Sends `sig` (e.g. `SIGUSR1`) to all processes owned by the current UID whose
/// `/proc/<pid>/comm` matches `comm_name`.
fn signal_owned_processes(comm_name: &str, sig: i32) {
    let uid = current_uid();
    let Ok(entries) = fs::read_dir("/proc") else {
        return;
    };
    for entry in entries.flatten() {
        let Ok(name) = entry.file_name().into_string() else {
            continue;
        };
        let Ok(pid) = name.parse::<i32>() else {
            continue;
        };
        let proc_dir = entry.path();
        let Ok(comm) = fs::read_to_string(proc_dir.join("comm")) else {
            continue;
        };
        if comm.trim() != comm_name {
            continue;
        }
        if !proc_owned_by_uid(&proc_dir, uid) {
            continue;
        }
        // SAFETY: sending SIGUSR1 to our own UID's process.
        unsafe {
            libc::kill(pid, sig);
        }
    }
}

/// Writes non-blocking OSC 10/11/12/4 palette sequences to `/dev/pts/*`
/// devices owned by active `foot` processes.
fn broadcast_osc_to_foot_ptys(p: &MaterialYouPalette) {
    let uid = current_uid();
    let mut seq = format!(
        "\x1b]10;{}\x1b\\\x1b]11;{}\x1b\\\x1b]12;{}\x1b\\",
        hex(p.on_surface),
        hex(p.obsidian.window_bg),
        hex(p.primary),
    );
    for (idx, c) in p.ansi_16.iter().enumerate() {
        seq.push_str(&format!("\x1b]4;{idx};{}\x1b\\", hex(*c)));
    }
    let bytes = seq.as_bytes();

    let Ok(entries) = fs::read_dir("/proc") else {
        return;
    };
    let mut seen_ptys: Vec<PathBuf> = Vec::new();
    for entry in entries.flatten() {
        let Ok(name) = entry.file_name().into_string() else {
            continue;
        };
        if name.parse::<i32>().is_err() {
            continue;
        }
        let proc_dir = entry.path();
        let Ok(comm) = fs::read_to_string(proc_dir.join("comm")) else {
            continue;
        };
        if !comm.trim().starts_with("foot") || !proc_owned_by_uid(&proc_dir, uid) {
            continue;
        }
        if let Ok(fds) = fs::read_dir(proc_dir.join("fd")) {
            for fd in fds.flatten() {
                if let Ok(target) = fs::read_link(fd.path())
                    && target.starts_with("/dev/pts/")
                    && !seen_ptys.contains(&target)
                {
                    seen_ptys.push(target.clone());
                    if let Ok(mut file) = fs::OpenOptions::new()
                        .write(true)
                        .custom_flags(libc::O_NONBLOCK | libc::O_NOCTTY)
                        .open(&target)
                    {
                        let _ = file.write_all(bytes);
                    }
                }
            }
        }
    }
}

/// Scans `$XDG_RUNTIME_DIR/nvim.*.0` msgpack-RPC sockets and sends a
/// notification invoking `pcall(function() require('denial_my').reload() end)`.
fn broadcast_neovim_rpc(runtime_dir: &std::path::Path) {
    // Msgpack-RPC notification: [2, "nvim_exec_lua", ["pcall(function() require('denial_my').reload() end)", []]]
    let method = b"nvim_exec_lua";
    let lua = b"pcall(function() require('denial_my').reload() end)";
    let mut msg = Vec::with_capacity(method.len() + lua.len() + 16);
    msg.push(0x93); // fixarray(3)
    msg.push(0x02); // notification type = 2
    msg.push(0xa0 | (method.len() as u8)); // fixstr(13)
    msg.extend_from_slice(method);
    msg.push(0x92); // fixarray(2) params
    msg.push(0xd9); // str8
    msg.push(lua.len() as u8);
    msg.extend_from_slice(lua);
    msg.push(0x90); // empty array []

    let Ok(entries) = fs::read_dir(runtime_dir) else {
        return;
    };
    for entry in entries.flatten() {
        let name = entry.file_name();
        let Some(name_str) = name.to_str() else {
            continue;
        };
        if name_str.starts_with("nvim.")
            && name_str.ends_with(".0")
            && let Ok(mut stream) = UnixStream::connect(entry.path())
        {
            let _ = stream.set_write_timeout(Some(std::time::Duration::from_millis(20)));
            let _ = stream.write_all(&msg);
        }
    }
}

fn proc_owned_by_uid(proc_dir: &std::path::Path, uid: u32) -> bool {
    let Ok(status) = fs::read_to_string(proc_dir.join("status")) else {
        return false;
    };
    for line in status.lines() {
        if let Some(rest) = line.strip_prefix("Uid:")
            && let Some(real_uid) = rest.split_whitespace().next()
        {
            return real_uid.parse::<u32>().ok() == Some(uid);
        }
    }
    false
}
