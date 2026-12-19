#!/usr/bin/env bash
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEME_NAME="Google-Android-Material"
USER_ICONS="${XDG_DATA_HOME:-$HOME/.local/share}/icons"
THEME_DST="$USER_ICONS/$THEME_NAME"
HICOLOR_PNG="$USER_ICONS/hicolor/256x256/apps"
HICOLOR_SVG="$USER_ICONS/hicolor/scalable/apps"

if [[ "${1:-}" == "--uninstall" ]]; then
  rm -rf "$THEME_DST"
  for dir in "$HICOLOR_PNG" "$HICOLOR_SVG"; do
    if [[ -d "$dir" ]]; then
      find "$dir" -maxdepth 1 -type l -lname "$THEME_DST/*" -delete
    fi
  done
  echo "Uninstalled $THEME_NAME"
  exit 0
fi

# Clean previous symlinks into hicolor so stale SVG links don't shadow real PNGs.
for dir in "$HICOLOR_PNG" "$HICOLOR_SVG"; do
  if [[ -d "$dir" ]]; then
    find "$dir" -maxdepth 1 -type l -lname "$THEME_DST/*" -delete
  fi
done

rm -rf "$THEME_DST"
mkdir -p "$THEME_DST/256x256/apps" "$THEME_DST/scalable/apps" "$HICOLOR_PNG" "$HICOLOR_SVG"
cp -a "$SRC_DIR/index.theme" "$THEME_DST/index.theme"
if [[ -d "$SRC_DIR/256x256/apps" ]]; then
  cp -a "$SRC_DIR/256x256/apps/." "$THEME_DST/256x256/apps/"
fi
if [[ -d "$SRC_DIR/scalable/apps" ]]; then
  cp -a "$SRC_DIR/scalable/apps/." "$THEME_DST/scalable/apps/"
fi

if [[ "${1:-}" != "--theme-only" ]]; then
  for png in "$THEME_DST/256x256/apps"/*.png; do
    [[ -e "$png" ]] || continue
    ln -sfn "$png" "$HICOLOR_PNG/$(basename "$png")"
  done
  for svg in "$THEME_DST/scalable/apps"/*.svg; do
    [[ -e "$svg" ]] || continue
    base="$(basename "$svg" .svg)"
    # Only link fallback SVG when no real ChromeOS/Googlebook PNG exists.
    if [[ ! -e "$THEME_DST/256x256/apps/$base.png" ]]; then
      ln -sfn "$svg" "$HICOLOR_SVG/$base.svg"
    fi
  done
fi

if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -f -t "$THEME_DST" >/dev/null 2>&1 || true
fi

echo "Installed $THEME_NAME (real ChromeOS & Googlebook OS PNGs + SVG fallbacks) to $THEME_DST"
