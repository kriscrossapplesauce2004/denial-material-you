# Google Android Material Icon Pack

Adaptive Material You / Google / Android icon pack for Denial and Linux desktops.

## What's included

- **Built-in shell icon pack** (`plugin/denial_material_you/lib/src/widgets/google_icon_pack.dart`): active immediately across Denial's launcher, dock, notifications, and window title bars — no manual install needed.
- **Standalone Freedesktop SVG icon theme** (`icons/google-android-icons/`): 30 adaptive 96×96 Google/Android SVGs + 130+ Freedesktop/KDE/GNOME/Denial symlinks (`org.denialwm.Settings`, `org.kde.dolphin`, `kitty`, `Alacritty`, `ghostty`, `gwenview`, `kate`, `mpv`, `vlc`, `btop`, `spectacle`, `pavucontrol`, `plasmadiscover`, `Bazaar`, etc.), while leaving third-party brand marks (Chrome, Discord, Steam, Spotify, VS Code, Zed, etc.) intact.

## Install system-wide for GTK / Qt / Denial apps

```bash
./icons/google-android-icons/install.sh
```

To regenerate the SVGs and symlinks after editing `generate.py`:

```bash
python3 ./icons/google-android-icons/generate.py
```

To uninstall:

```bash
./icons/google-android-icons/install.sh --uninstall
```
