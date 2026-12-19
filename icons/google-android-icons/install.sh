#!/usr/bin/env bash
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEME_NAME="Google-Android-Material"
USER_ICONS="${XDG_DATA_HOME:-$HOME/.local/share}/icons"
THEME_DST="$USER_ICONS/$THEME_NAME"
HICOLOR_APPS="$USER_ICONS/hicolor/scalable/apps"

if [[ "${1:-}" == "--uninstall" ]]; then
  rm -rf "$THEME_DST"
  if [[ -d "$HICOLOR_APPS" ]]; then
    find "$HICOLOR_APPS" -maxdepth 1 -type l -lname "$THEME_DST/*" -delete
  fi
  echo "Uninstalled $THEME_NAME"
  exit 0
fi

mkdir -p "$THEME_DST/scalable/apps" "$HICOLOR_APPS"
cp -a "$SRC_DIR/index.theme" "$THEME_DST/index.theme"
cp -a "$SRC_DIR/scalable/apps/." "$THEME_DST/scalable/apps/"

# Also symlink into ~/.local/share/icons/hicolor/scalable/apps so Denial's
# desktop app scanner (which checks ~/.local/share/icons/hicolor first) picks
# up the Google/Android icons immediately for every matching .desktop app.
if [[ "${1:-}" != "--theme-only" ]]; then
  for svg in "$THEME_DST/scalable/apps"/*.svg; do
    base="$(basename "$svg")"
    ln -sfn "$svg" "$HICOLOR_APPS/$base"
  done
fi

if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -f -t "$THEME_DST" >/dev/null 2>&1 || true
fi

echo "Installed $THEME_NAME to $THEME_DST"
echo "Set GTK/Qt icon theme to '$THEME_NAME' (or leave default for Denial hicolor overrides)."
