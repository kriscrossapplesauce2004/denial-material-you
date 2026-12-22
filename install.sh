#!/usr/bin/env bash
# Installs Denial Material You, or updates it: the same line does both.
#
#   curl -fsSL https://raw.githubusercontent.com/kriscrossapplesauce2004/denial-material-you/master/install.sh | bash
#
# Options go after `bash -s --`; --help lists them.
set -euo pipefail

REPO='https://github.com/kriscrossapplesauce2004/denial-material-you'
PLUGIN='denial_material_you'
# Denial's own desktop and phone mode with our changes, and what it stands in for.
DESKTOP='denial_desktop_material_you'
DENIAL_DESKTOP='denial_desktop'
# Bars of Denial's own. Only one plugin can draw the bar.
BARS='denial_top_bar denial_taskbar'

usage() {
  cat <<'TEXT'
Installs Denial Material You, or updates it to the newest version.

It finds out by itself whether this is a phone, and what to turn off.

  --phone        the phone's parts on a computer too: phone mode, popups and
                 lock screen, from a changed copy of Denial's desktop plugin
  --no-phone     Denial's own phone mode, popups and lock screen
  --icons        also the Google icon theme
  --wallpapers   also the Googlebook wallpapers, about 170 MB from Google Drive
  --all          the icons and the wallpapers
  --ref REF      a branch, tag or commit instead of master
  --replace      switch from a local folder to the published version without
                 asking; the folder itself is not changed
  --no-apply     change the selection, but don't rebuild the desktop yet
  --remove       turn it all off and bring back what it replaced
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
ask() {
  local answer=''
  { printf '%s [y/N] ' "$1" >/dev/tty && read -r answer </dev/tty; } 2>/dev/null || return 1
  [[ "$answer" =~ ^[Yy]([Ee][Ss])?$ ]]
}
confirm() { [[ "$yes" == 1 ]] || ask "$1"; }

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
    fail 'The package is installed, but denial-plugins is not on your PATH.'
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
    fail 'The build failed, so the previous desktop is still running.' \
      'denial-plugins status   says why' \
      'denial-plugins undo     goes back to the plugins from before'
}

# Whether Denial runs phone mode here. Its own setting answers that; the last
# two are for a shell outside the session, such as SSH.
on_phone() {
  local profile="${DENIAL_SHELL_PROFILE:-}" pid
  if [[ -z "$profile" ]]; then
    for pid in $(pgrep -u "$EUID" -x deniald 2>/dev/null || true); do
      profile="$({ tr '\0' '\n' <"/proc/$pid/environ"; } 2>/dev/null |
        sed -n 's/^DENIAL_SHELL_PROFILE=//p' || true)"
    done
  fi
  if [[ -z "$profile" && -r "$session_conf" ]]; then
    profile="$(sed -nE "s/^[[:space:]]*(export[[:space:]]+)?DENIAL_SHELL_PROFILE=[\"']?([a-z]+).*/\2/p" \
      "$session_conf" | tail -n1)"
  fi
  [[ "$profile" == mobile ]]
}

# Denial needs exactly one desktop plugin, so one goes as the other comes.
own_desktop() {
  denial-plugins remove "$DESKTOP" >/dev/null
  denial-plugins add "$DENIAL_DESKTOP" >/dev/null
}

remove() {
  local main=0 desktop=0
  plugin_is "$PLUGIN" selected true && main=1
  plugin_is "$DESKTOP" selected true && desktop=1
  ((main || desktop)) || { step 'Denial Material You is not turned on.'; return; }
  step 'Turning Denial Material You off'
  if ((desktop)); then
    note "Bringing back $DENIAL_DESKTOP"
    own_desktop
  fi
  if ((main)); then
    denial-plugins remove "$PLUGIN" >/dev/null
    local bars='denial_top_bar' bar
    [[ -s "$replaced" ]] && bars="$(<"$replaced")"
    for bar in $bars; do
      note "Bringing back $bar"
      denial-plugins add "$bar" >/dev/null
    done
  fi
  apply
  rm -f -- "$replaced" "$chosen"
  note 'Your settings are kept.'
}

# Asks before anything changes when NAME comes from a folder of the user's.
# --yes doesn't answer this one; --replace does.
check_folder() { # NAME
  plugin_is "$1" installed true && plugin_is "$1" kind local || return 0
  local from
  from="$(plugin_value "$1" from)"
  [[ "$replace" == 1 ]] && return 0
  step "$1 is installed from a local folder:"
  note "${from:-unknown folder}"
  if ask 'Switch to the published version? The folder itself is not changed.'; then
    replace=1
    return 0
  fi
  fail 'Nothing was changed.' \
    'To switch to the published version, run this again with --replace.' \
    "To update the local folder instead: git -C '$from' pull && denial-plugins apply"
}

add_published() { # NAME
  local add=(denial-plugins --path "plugin/$1" --ref "$ref" add "$REPO.git") said
  # Turning off a plugin that is already off is an error to the manager.
  if plugin_is "$1" selected true && plugin_is "$1" kind local; then
    denial-plugins remove "$1" >/dev/null
  elif plugin_is "$1" selected true; then
    said="$("${add[@]}" 2>&1 >/dev/null)" && return 0
    if [[ "$said" != *'different source'* ]]; then
      printf '%s\n' "$said" >&2
      fail "The plugin manager couldn’t get $1 from $REPO ($ref)."
    fi
    # Another branch is another source, which it takes only once this is off.
    note "Switching $1 to $ref"
    denial-plugins remove "$1" >/dev/null
    "${add[@]}" >/dev/null && return 0
    denial-plugins add "$1" >/dev/null || true
    fail "The plugin manager couldn’t get $1 from $REPO ($ref)." \
      'The version from before is still selected.'
  fi
  "${add[@]}" >/dev/null ||
    fail "The plugin manager couldn’t get $1 from $REPO ($ref)."
}

install() {
  local bar off=()
  # What was asked for, now or on an earlier run; else what is on; else what
  # this machine is.
  if [[ -n "$phone" ]]; then
    mkdir -p "${chosen%/*}"
    printf '%s\n' "$phone" >"$chosen"
  elif [[ -s "$chosen" ]]; then
    phone="$(<"$chosen")"
  elif plugin_is "$DESKTOP" selected true; then
    phone=1
  elif on_phone; then
    step 'Phone detected: including phone mode'
    phone=1
  else
    phone=0
  fi
  check_folder "$PLUGIN"
  if [[ "$phone" == 1 ]]; then check_folder "$DESKTOP"; fi

  if plugin_is "$PLUGIN" installed true; then
    step "Updating Denial Material You ($ref)"
  else
    step "Installing Denial Material You ($ref)"
  fi
  add_published "$PLUGIN"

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

  if [[ "$phone" == 1 ]]; then
    add_published "$DESKTOP"
    if plugin_is "$DENIAL_DESKTOP" selected true; then
      note "Swapping $DENIAL_DESKTOP for $DESKTOP"
      denial-plugins remove "$DENIAL_DESKTOP" >/dev/null
    fi
  elif plugin_is "$DESKTOP" selected true; then
    note "Bringing back $DENIAL_DESKTOP"
    own_desktop
  fi

  if [[ "$phone" == 1 && "$apply" == 1 ]]; then
    step 'Building the desktop and switching to it; your apps stay open'
    # The copy of Denial's desktop is what a newer Denial is most likely to
    # turn down, so the rest gets a try without it.
    if ! denial-plugins apply --update; then
      step "The build failed. Trying again with Denial’s own phone mode and popups"
      own_desktop
      apply
      note 'The changed phone mode is off. It may not support this version of Denial yet.'
      note 'To try again after an update, run the same line.'
    fi
  else
    apply --update
  fi
  # Last: a download that fails here leaves the desktop done.
  extras
}

main() {
  ref="${DMY_REF:-master}" icons=0 wallpapers=0 apply=1 yes=0 replace=0 phone=''
  local removing=0
  while (($#)); do
    case "$1" in
      --phone) phone=1 ;;
      --no-phone) phone=0 ;;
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
      *) usage >&2; fail "Unknown option: $1" ;;
    esac
    shift
  done

  ((EUID)) || fail 'Run this as yourself, not as root. It asks before it uses sudo.'
  : "${HOME:?}"
  local state="${XDG_STATE_HOME:-$HOME/.local/state}"
  replaced="$state/denial-material-you/replaced-bars"
  chosen="$state/denial-material-you/phone"
  session_conf="${DMY_SESSION_CONF:-/etc/denial/session.conf}"
  scratch="$(mktemp -d)"
  trap 'rm -rf -- "$scratch"' EXIT

  if ! command -v denial-plugins >/dev/null; then
    [[ "$removing" == 1 ]] && fail 'Denial’s plugin manager isn’t installed, so there is nothing to remove.'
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
