#!/usr/bin/env bash
# Installs Denial Material You, or updates it: the same line does both.
#
#   curl -fsSL https://raw.githubusercontent.com/kriscrossapplesauce2004/denial-material-you/master/install.sh | bash
#
# Options go after `bash -s --`; --help lists them.
set -euo pipefail

REPO='https://github.com/kriscrossapplesauce2004/denial-material-you'
PLUGIN='denial_material_you'
PLUGIN_PATH='plugin/denial_material_you'
# Bars of Denial's own. Only one plugin can draw the bar.
BARS='denial_top_bar denial_taskbar'

usage() {
  cat <<'TEXT'
Installs Denial Material You, or updates it to the newest version.

  --icons        also the Google icon theme
  --wallpapers   also the Googlebook wallpapers, about 170 MB from Google Drive
  --all          both of those
  --ref REF      a branch, tag or commit instead of master
  --replace      use the published version in place of your own folder of it
  --no-apply     change the selection, but don't rebuild the desktop yet
  --remove       turn the plugin off and bring back the bar it replaced
  --yes          don't ask before installing Denial's plugin manager
  --help         this text
TEXT
}

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  BLUE=$'\e[1;34m' RED=$'\e[1;31m' PLAIN=$'\e[0m'
else
  BLUE='' RED='' PLAIN=''
fi
step() { printf '%s==>%s %s\n' "$BLUE" "$PLAIN" "$*"; }
note() { printf '    %s\n' "$*"; }
fail() {
  printf '%serror:%s %s\n' "$RED" "$PLAIN" "$1" >&2
  shift
  (($#)) && printf '       %s\n' "$@" >&2
  exit 1
}

# The script itself comes in on standard input, so answers can't.
confirm() {
  [[ "$yes" == 1 ]] && return 0
  local answer=''
  { printf '%s [y/N] ' "$1" >/dev/tty && read -r answer </dev/tty; } 2>/dev/null || return 1
  [[ "$answer" =~ ^[Yy]([Ee][Ss])?$ ]]
}

# One plugin per line, whatever way the manager lays its JSON out.
plugins() {
  printf '%s\n' "$list" | tr -d '\n' | sed 's/"name" *:/\n&/g' | grep '^"name"' || true
}
plugin_is() { # NAME KEY VALUE
  plugins | grep -E "\"name\" *: *\"$1\"" | grep -qE "\"$2\" *: *\"?$3\"?[ ,}]"
}
plugin_value() { # NAME KEY
  plugins | grep -E "\"name\" *: *\"$1\"" |
    sed -nE "s/.*\"$2\" *: *\"([^\"]*)\".*/\1/p" | head -n1
}

install_manager() {
  local command
  if command -v pacman >/dev/null; then
    command='sudo pacman -S --needed denial-plugin-manager'
  elif command -v apt-get >/dev/null; then
    command='sudo apt-get install denial-plugin-manager'
  elif command -v dnf >/dev/null; then
    command='sudo dnf install denial-plugin-manager'
  elif command -v zypper >/dev/null; then
    command='sudo zypper install denial-plugin-manager'
  elif command -v apk >/dev/null; then
    command='doas apk add denial-plugin-manager'
  elif command -v nixos-version >/dev/null; then
    fail 'Denial’s plugin manager is off.' \
      'Set programs.denial.plugins.enable = true, rebuild, and run this again.'
  else
    fail 'Denial’s plugin manager is missing.' \
      'Install the package denial-plugin-manager and run this again.'
  fi
  step 'This needs Denial’s plugin manager, which isn’t installed yet:'
  note "$command"
  confirm 'Run that now?' ||
    fail 'Nothing was changed. Install it with the line above, then run this again.'
  $command </dev/tty
  command -v denial-plugins >/dev/null ||
    fail 'The package is in, but denial-plugins isn’t on your PATH.'
}

extras() {
  local folder="$scratch/repo" paths=()
  [[ "$icons" == 1 ]] && paths+=(icons/google-android-icons)
  [[ "$wallpapers" == 1 ]] && paths+=(tools)
  ((${#paths[@]})) || return 0
  command -v git >/dev/null || fail 'The icons and wallpapers need git.'
  git init -q "$folder"
  git -C "$folder" remote add origin "$REPO.git"
  git -C "$folder" sparse-checkout set "${paths[@]}"
  git -C "$folder" fetch -q --depth 1 --filter=blob:none origin "$ref"
  git -C "$folder" checkout -q FETCH_HEAD
  if [[ "$icons" == 1 ]]; then
    step 'Installing the icon theme'
    bash "$folder/icons/google-android-icons/install.sh"
  fi
  if [[ "$wallpapers" == 1 ]]; then
    step 'Downloading the wallpapers'
    bash "$folder/tools/gbos-wallpapers"
  fi
}

apply() {
  if [[ "$apply" == 0 ]]; then
    step 'Selected. To build it and switch over:'
    note 'denial-plugins apply'
    return
  fi
  step 'Building the desktop and switching to it; your apps stay open'
  denial-plugins apply "$@" ||
    fail 'That didn’t work, so the desktop that ran before still does.' \
      'denial-plugins status   says why' \
      'denial-plugins undo     goes back to the plugins from before'
}

remove() {
  plugin_is "$PLUGIN" selected true || { step 'It isn’t on.'; return; }
  step 'Turning Denial Material You off'
  denial-plugins remove "$PLUGIN" >/dev/null
  local bars='denial_top_bar' bar
  [[ -s "$replaced" ]] && bars="$(<"$replaced")"
  for bar in $bars; do
    note "Bringing back $bar"
    denial-plugins add "$bar" >/dev/null
  done
  apply
  rm -f -- "$replaced"
  note 'Your settings are kept in case you come back.'
}

install() {
  local known=0 from='' bar off=()
  plugin_is "$PLUGIN" installed true && known=1
  if [[ "$known" == 1 ]] && plugin_is "$PLUGIN" kind local; then
    from="$(plugin_value "$PLUGIN" from)"
    [[ "$replace" == 1 ]] ||
      fail "You run it from your own folder, ${from:-somewhere local}, so I left it alone." \
        "To update that copy:   git -C '$from' pull && denial-plugins apply" \
        'To switch to the published one, run this again with --replace.'
    denial-plugins remove "$PLUGIN" >/dev/null
  fi

  if [[ "$known" == 1 ]]; then
    step "Updating Denial Material You ($ref)"
  else
    step "Installing Denial Material You ($ref)"
  fi
  denial-plugins --path "$PLUGIN_PATH" --ref "$ref" add "$REPO.git" >/dev/null ||
    fail "The plugin manager couldn’t get it from $REPO ($ref)."

  for bar in $BARS; do
    if plugin_is "$bar" selected true; then
      note "Turning off $bar, which this replaces"
      denial-plugins remove "$bar" >/dev/null
      off+=("$bar")
    fi
  done
  # For --remove. An update finds none to turn off and keeps the first list.
  if ((${#off[@]})); then
    mkdir -p "${replaced%/*}"
    printf '%s\n' "${off[@]}" >"$replaced"
  fi

  apply --update
  # Last: a download that fails here leaves the desktop done.
  extras
}

main() {
  ref="${DMY_REF:-master}" icons=0 wallpapers=0 apply=1 yes=0 replace=0
  local removing=0
  while (($#)); do
    case "$1" in
      --icons) icons=1 ;;
      --wallpapers) wallpapers=1 ;;
      --all) icons=1 wallpapers=1 ;;
      --ref) ref="${2:?--ref needs a branch, tag or commit}"; shift ;;
      --ref=*) ref="${1#*=}" ;;
      --replace) replace=1 ;;
      --no-apply) apply=0 ;;
      --remove) removing=1 ;;
      --yes | -y) yes=1 ;;
      --help | -h) usage; return ;;
      *) usage >&2; fail "I don’t know $1." ;;
    esac
    shift
  done

  ((EUID)) || fail 'Run this as yourself, not as root. It asks before it uses sudo.'
  : "${HOME:?}"
  local state="${XDG_STATE_HOME:-$HOME/.local/state}"
  replaced="$state/denial-material-you/replaced-bars"
  scratch="$(mktemp -d)"
  trap 'rm -rf -- "$scratch"' EXIT

  if ! command -v denial-plugins >/dev/null; then
    [[ "$removing" == 1 ]] && fail 'Denial’s plugin manager isn’t installed, so neither is this.'
    command -v deniald >/dev/null || command -v denial-session >/dev/null ||
      fail 'This is a look for the Denial desktop, and Denial isn’t installed.' \
        'Get Denial first: https://denialwm.org'
    install_manager
  fi
  list="$(denial-plugins list --json)" ||
    fail 'denial-plugins couldn’t list your plugins. Is Denial up to date?'

  if [[ "$removing" == 1 ]]; then
    remove
  else
    install
    step 'Done. Run the same line again any time to update.'
  fi
}

# Last, so a download that breaks off halfway runs nothing.
main "$@"
