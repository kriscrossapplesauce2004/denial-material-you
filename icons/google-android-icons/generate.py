#!/usr/bin/env python3
"""Generates the Google Android Material Freedesktop SVG icon pack + symlinks."""

from pathlib import Path

ROOT = Path(__file__).resolve().parent
APPS = ROOT / "scalable" / "apps"
APPS.mkdir(parents=True, exist_ok=True)


def wrap_circle(bg: str, body: str) -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96" width="96" height="96">\n'
        '  <defs>\n'
        '    <clipPath id="disc"><circle cx="48" cy="48" r="44"/></clipPath>\n'
        '  </defs>\n'
        f'  <circle cx="48" cy="48" r="44" fill="{bg}"/>\n'
        '  <g clip-path="url(#disc)">\n'
        f'{body}\n'
        '  </g>\n'
        '</svg>\n'
    )


ICONS: dict[str, str] = {
    "google-files": wrap_circle(
        "#FFFFFF",
        """    <rect x="20" y="27" width="26" height="14" rx="5" fill="#EA4335"/>
    <rect x="42" y="31" width="34" height="11" rx="5" fill="#FBBC04"/>
    <rect x="20" y="37" width="56" height="35" rx="7" fill="#4285F4"/>
    <path d="M54 72 L76 72 L76 52 Z" fill="#34A853"/>""",
    ),
    "android-settings": wrap_circle(
        "#E8F0FE",
        """    <g fill="#1A73E8" transform="translate(48 48)">
      <rect x="-6" y="-27" width="12" height="54" rx="4"/>
      <rect x="-6" y="-27" width="12" height="54" rx="4" transform="rotate(60)"/>
      <rect x="-6" y="-27" width="12" height="54" rx="4" transform="rotate(120)"/>
      <circle cx="0" cy="0" r="19"/>
      <circle cx="0" cy="0" r="9.5" fill="#E8F0FE"/>
    </g>""",
    ),
    "android-terminal": wrap_circle(
        "#202124",
        """    <rect x="18" y="24" width="60" height="48" rx="9" fill="#2D3138"/>
    <path d="M29 38 L43 48 L29 58" fill="none" stroke="#34A853" stroke-width="6.5" stroke-linecap="round" stroke-linejoin="round"/>
    <line x1="49" y1="58" x2="67" y2="58" stroke="#8AB4F8" stroke-width="6.5" stroke-linecap="round"/>""",
    ),
    "google-photos": wrap_circle(
        "#FFFFFF",
        """    <path d="M48 48 A15 15 0 1 1 48 18 Z" fill="#EA4335"/>
    <path d="M48 48 A15 15 0 1 1 78 48 Z" fill="#FBBC04"/>
    <path d="M48 48 A15 15 0 1 1 48 78 Z" fill="#34A853"/>
    <path d="M48 48 A15 15 0 1 1 18 48 Z" fill="#4285F4"/>""",
    ),
    "google-calendar": wrap_circle(
        "#FFFFFF",
        """    <rect x="21" y="21" width="54" height="54" rx="9" fill="#4285F4"/>
    <rect x="65" y="21" width="10" height="44" fill="#FBBC04"/>
    <rect x="21" y="65" width="44" height="10" fill="#34A853"/>
    <rect x="65" y="65" width="10" height="10" fill="#EA4335"/>
    <rect x="31" y="31" width="34" height="34" rx="3" fill="#FFFFFF"/>
    <text x="48" y="56" text-anchor="middle" font-family="Google Sans, Roboto, sans-serif" font-weight="700" font-size="24" fill="#1A73E8">31</text>""",
    ),
    "google-clock": wrap_circle(
        "#1A73E8",
        """    <circle cx="48" cy="48" r="30" fill="#E8F0FE"/>
    <line x1="48" y1="48" x2="48" y2="28" stroke="#1A73E8" stroke-width="6" stroke-linecap="round"/>
    <line x1="48" y1="48" x2="62" y2="55" stroke="#1A73E8" stroke-width="6" stroke-linecap="round"/>
    <circle cx="48" cy="48" r="4" fill="#EA4335"/>""",
    ),
    "google-calculator": wrap_circle(
        "#1A73E8",
        """    <rect x="0" y="0" width="48" height="48" fill="#4285F4"/>
    <rect x="48" y="0" width="48" height="48" fill="#1A73E8"/>
    <rect x="0" y="48" width="48" height="48" fill="#1A73E8"/>
    <rect x="48" y="48" width="48" height="48" fill="#00ACC1"/>
    <g stroke="#FFFFFF" stroke-width="5" stroke-linecap="round">
      <line x1="24" y1="31" x2="38" y2="31"/><line x1="31" y1="24" x2="31" y2="38"/>
      <line x1="58" y1="31" x2="72" y2="31"/>
      <line x1="25" y1="60" x2="37" y2="72"/><line x1="37" y1="60" x2="25" y2="72"/>
      <line x1="58" y1="63" x2="72" y2="63"/><line x1="58" y1="71" x2="72" y2="71"/>
    </g>""",
    ),
    "google-keep": wrap_circle(
        "#FBBC04",
        """    <path d="M48 23 C37 23 30 31 30 41 C30 48 34 53 38 57 L38 64 L58 64 L58 57 C62 53 66 48 66 41 C66 31 59 23 48 23 Z" fill="#FFFFFF"/>
    <rect x="40" y="67" width="16" height="5" rx="2.5" fill="#FFFFFF"/>""",
    ),
    "google-docs": wrap_circle(
        "#4285F4",
        """    <path d="M31 22 H55 L67 34 V74 H31 Z" fill="#FFFFFF"/>
    <path d="M55 22 V34 H67 Z" fill="#AECBFA"/>
    <g stroke="#4285F4" stroke-width="4.2" stroke-linecap="round">
      <line x1="38" y1="45" x2="58" y2="45"/>
      <line x1="38" y1="54" x2="58" y2="54"/>
      <line x1="38" y1="63" x2="51" y2="63"/>
    </g>""",
    ),
    "google-sheets": wrap_circle(
        "#34A853",
        """    <rect x="27" y="25" width="42" height="46" rx="5" fill="#FFFFFF"/>
    <g stroke="#34A853" stroke-width="3.5">
      <line x1="27" y1="41" x2="69" y2="41"/>
      <line x1="27" y1="56" x2="69" y2="56"/>
      <line x1="45" y1="25" x2="45" y2="71"/>
    </g>""",
    ),
    "google-slides": wrap_circle(
        "#F29900",
        """    <rect x="24" y="27" width="48" height="42" rx="6" fill="#FFFFFF"/>
    <rect x="33" y="37" width="30" height="22" rx="3" fill="#FBBC04"/>""",
    ),
    "google-play": wrap_circle(
        "#FFFFFF",
        """    <path d="M27 22 L52 48 L27 74 Z" fill="#4285F4"/>
    <path d="M27 22 L62 40 L52 48 Z" fill="#34A853"/>
    <path d="M27 74 L52 48 L62 56 Z" fill="#EA4335"/>
    <path d="M62 40 L75 48 L62 56 L52 48 Z" fill="#FBBC04"/>""",
    ),
    "google-video": wrap_circle(
        "#FFFFFF",
        """    <rect x="19" y="25" width="58" height="46" rx="10" fill="#4285F4"/>
    <rect x="19" y="25" width="29" height="23" fill="#EA4335"/>
    <rect x="48" y="25" width="29" height="23" fill="#FBBC04"/>
    <rect x="48" y="48" width="29" height="23" fill="#34A853"/>
    <rect x="27" y="33" width="42" height="30" rx="5" fill="#FFFFFF"/>
    <path d="M43 40 L59 48 L43 56 Z" fill="#1A73E8"/>""",
    ),
    "youtube-music": wrap_circle(
        "#FF0033",
        """    <circle cx="48" cy="48" r="26" fill="none" stroke="#FFFFFF" stroke-width="5"/>
    <path d="M41 36 L61 48 L41 60 Z" fill="#FFFFFF"/>""",
    ),
    "android-sound": wrap_circle(
        "#4F46E5",
        """    <g stroke="#FFFFFF" stroke-width="7" stroke-linecap="round">
      <line x1="30" y1="40" x2="30" y2="56"/>
      <line x1="48" y1="28" x2="48" y2="68"/>
      <line x1="66" y1="36" x2="66" y2="60"/>
    </g>""",
    ),
    "google-camera": wrap_circle(
        "#3C4043",
        """    <rect x="22" y="31" width="52" height="38" rx="9" fill="#FFFFFF"/>
    <path d="M35 31 L40 24 H56 L61 31 Z" fill="#FFFFFF"/>
    <circle cx="48" cy="50" r="13" fill="#4285F4"/>
    <circle cx="48" cy="50" r="7" fill="#1A73E8"/>
    <circle cx="65" cy="39" r="3.2" fill="#34A853"/>""",
    ),
    "android-screenshot": wrap_circle(
        "#00ACC1",
        """    <g fill="none" stroke="#FFFFFF" stroke-width="6" stroke-linecap="round" stroke-linejoin="round">
      <path d="M26 38 V26 H38"/>
      <path d="M58 26 H70 V38"/>
      <path d="M70 58 V70 H58"/>
      <path d="M38 70 H26 V58"/>
    </g>
    <circle cx="48" cy="48" r="9" fill="#FFFFFF"/>""",
    ),
    "google-recorder": wrap_circle(
        "#D93025",
        """    <g stroke="#FFFFFF" stroke-width="6.5" stroke-linecap="round">
      <line x1="26" y1="42" x2="26" y2="54"/>
      <line x1="37" y1="32" x2="37" y2="64"/>
      <line x1="48" y1="24" x2="48" y2="72"/>
      <line x1="59" y1="34" x2="59" y2="62"/>
      <line x1="70" y1="41" x2="70" y2="55"/>
    </g>""",
    ),
    "google-messages": wrap_circle(
        "#1A73E8",
        """    <path d="M24 30 C24 25 28 22 33 22 H63 C68 22 72 25 72 30 V54 C72 59 68 62 63 62 H41 L28 73 V62 C25 61 24 58 24 54 Z" fill="#FFFFFF"/>
    <g stroke="#1A73E8" stroke-width="4.5" stroke-linecap="round">
      <line x1="35" y1="36" x2="61" y2="36"/>
      <line x1="35" y1="46" x2="54" y2="46"/>
    </g>""",
    ),
    "google-phone": wrap_circle(
        "#1A73E8",
        """    <path d="M32 25 C28 25 25 29 25 34 C25 55 41 71 62 71 C67 71 71 68 71 64 L68 54 C67 51 64 50 61 51 L54 53 C49 50 46 47 43 42 L45 35 C46 32 45 29 42 28 Z" fill="#FFFFFF"/>""",
    ),
    "google-contacts": wrap_circle(
        "#E8F0FE",
        """    <circle cx="48" cy="36" r="12" fill="#1A73E8"/>
    <path d="M26 70 C26 57 36 52 48 52 C60 52 70 57 70 70 Z" fill="#1A73E8"/>""",
    ),
    "google-mail": wrap_circle(
        "#FFFFFF",
        """    <g stroke-width="10" stroke-linecap="round">
      <line x1="25" y1="33" x2="25" y2="66" stroke="#4285F4"/>
      <line x1="71" y1="33" x2="71" y2="66" stroke="#34A853"/>
      <line x1="71" y1="33" x2="48" y2="52" stroke="#FBBC04"/>
      <line x1="25" y1="33" x2="48" y2="52" stroke="#EA4335"/>
    </g>""",
    ),
    "google-maps": wrap_circle(
        "#FFFFFF",
        """    <path d="M31 46 L48 77 L65 46 Z" fill="#34A853"/>
    <circle cx="48" cy="40" r="19" fill="#4285F4"/>
    <path d="M48 40 L31 30 A19 19 0 0 1 63 28 Z" fill="#EA4335"/>
    <path d="M48 40 L31 30 A19 19 0 0 0 32 50 Z" fill="#FBBC04"/>
    <circle cx="48" cy="40" r="8" fill="#FFFFFF"/>""",
    ),
    "android-monitor": wrap_circle(
        "#137333",
        """    <path d="M18 52 H32 L40 31 L50 65 L58 44 L64 52 H78" fill="none" stroke="#FFFFFF" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>""",
    ),
    "android-storage": wrap_circle(
        "#455A64",
        """    <rect x="22" y="29" width="52" height="16" rx="5" fill="#FFFFFF"/>
    <rect x="22" y="51" width="52" height="16" rx="5" fill="#FFFFFF"/>
    <circle cx="32" cy="37" r="3.5" fill="#4285F4"/>
    <circle cx="32" cy="59" r="3.5" fill="#34A853"/>""",
    ),
    "android-archive": wrap_circle(
        "#F29900",
        """    <rect x="24" y="25" width="48" height="46" rx="7" fill="#FFFFFF"/>
    <rect x="44" y="25" width="8" height="24" fill="#F29900"/>
    <rect x="41" y="47" width="14" height="10" rx="3" fill="#4285F4"/>""",
    ),
    "google-security": wrap_circle(
        "#1E8E3E",
        """    <path d="M48 21 L70 30 V48 C70 62 60 72 48 76 C36 72 26 62 26 48 V30 Z" fill="#FFFFFF"/>
    <path d="M38 48 L45 55 L60 40" fill="none" stroke="#1E8E3E" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>""",
    ),
    "android-update": wrap_circle(
        "#1A73E8",
        """    <path d="M48 26 V54 M36 44 L48 56 L60 44" fill="none" stroke="#FFFFFF" stroke-width="6.5" stroke-linecap="round" stroke-linejoin="round"/>
    <line x1="30" y1="67" x2="66" y2="67" stroke="#FFFFFF" stroke-width="6.5" stroke-linecap="round"/>""",
    ),
    "google-play-games": wrap_circle(
        "#FFFFFF",
        """    <path d="M30 35 H66 C73 35 77 41 75 50 L72 62 C71 66 66 67 63 63 L56 56 H40 L33 63 C30 67 25 66 24 62 L21 50 C19 41 23 35 30 35 Z" fill="#34A853"/>
    <path d="M34 41 V51 M29 46 H39" stroke="#FFFFFF" stroke-width="4" stroke-linecap="round"/>
    <circle cx="62" cy="43" r="3" fill="#FFFFFF"/>
    <circle cx="57" cy="49" r="3" fill="#FFFFFF"/>""",
    ),
    "android-developer": wrap_circle(
        "#1E293B",
        """    <path d="M37 36 L25 48 L37 60 M59 36 L71 48 L59 60 M51 32 L45 64" fill="none" stroke="#8AB4F8" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>""",
    ),
}

ALIASES: dict[str, list[str]] = {
    "google-files": [
        "org.kde.dolphin",
        "dolphin",
        "org.gnome.Nautilus",
        "nautilus",
        "org.xfce.thunar",
        "org.xfce.filemanager",
        "thunar",
        "pcmanfm",
        "pcmanfm-qt",
        "nemo",
        "caja",
        "dev.opal.Files",
        "system-file-manager",
    ],
    "android-settings": [
        "org.denialwm.Settings",
        "systemsettings",
        "preferences-system",
        "preferences-desktop",
        "org.xfce.settings.manager",
        "nwg-look",
        "kvantum",
        "breezestyleconfig",
        "darklystyleconfig",
    ],
    "android-terminal": [
        "kitty",
        "Alacritty",
        "com.mitchellh.ghostty",
        "ghostty",
        "foot",
        "konsole",
        "org.kde.konsole",
        "wezterm",
        "org.xfce.terminal",
        "org.xfce.terminalemulator",
        "dev.opal.Terminal",
        "utilities-terminal",
    ],
    "google-photos": [
        "gwenview",
        "org.kde.gwenview",
        "dev.opal.Photos",
        "org.gnome.Loupe",
        "org.gnome.eog",
        "imv",
        "feh",
    ],
    "google-calendar": [
        "com.danklinux.dankcalendar",
        "org.gnome.Calendar",
        "korganizer",
        "org.kde.korganizer",
    ],
    "google-clock": [
        "org.kde.kclock",
        "kclock",
        "org.gnome.clocks",
        "chronometer",
    ],
    "google-calculator": [
        "accessories-calculator",
        "kcalc",
        "org.kde.kcalc",
        "org.gnome.Calculator",
        "qalculate-gtk",
        "galculator",
    ],
    "google-keep": [
        "dev.duxlabs.shell.notepad",
        "knotes",
        "gnote",
    ],
    "google-docs": [
        "kate",
        "org.kde.kate",
        "kwrite",
        "org.kde.kwrite",
        "dev.opal.TextEditor",
        "org.gnome.TextEditor",
        "gedit",
        "micro",
        "gvim",
        "mousepad",
        "libreoffice-writer",
    ],
    "google-sheets": ["libreoffice-calc", "gnumeric"],
    "google-slides": ["libreoffice-impress"],
    "google-play": [
        "io.github.kolunmi.Bazaar",
        "plasmadiscover",
        "org.kde.discover",
        "org.orbit.FlatpakStore",
        "org.gnome.Software",
        "cachyos-pi",
        "pamac-manager",
        "octopi",
    ],
    "google-video": [
        "mpv",
        "vlc",
        "haruna",
        "org.kde.haruna",
        "dev.opal.Media",
        "org.gnome.Totem",
    ],
    "youtube-music": [
        "kew",
        "elisa",
        "org.kde.elisa",
        "rhythmbox",
        "amberol",
        "audacious",
    ],
    "android-sound": [
        "org.pulseaudio.pavucontrol",
        "pavucontrol",
        "multimedia-volume-control",
        "easyeffects",
    ],
    "google-camera": [
        "org.gnome.Snapshot",
        "cheese",
        "kamoso",
        "qv4l2",
        "qvidcap",
    ],
    "android-screenshot": [
        "spectacle",
        "org.kde.spectacle",
        "swappy",
        "flameshot",
    ],
    "google-recorder": [
        "re.fossplant.songrec",
        "org.gnome.SoundRecorder",
    ],
    "google-messages": [
        "org.denialwm.Messages",
    ],
    "google-phone": [
        "phone",
        "kdeconnect",
        "dev.smartconnect.Linux",
        "scrcpy",
    ],
    "google-contacts": [
        "kaddressbook",
        "org.gnome.Contacts",
    ],
    "google-mail": [
        "thunderbird",
        "org.mozilla.Thunderbird",
        "kmail",
        "geary",
        "org.xfce.mailreader",
    ],
    "google-maps": [
        "org.gnome.Maps",
        "marble",
        "map-globe",
    ],
    "android-monitor": [
        "btop",
        "htop",
        "nvtop",
        "utilities-system-monitor",
        "plasma-systemmonitor",
        "filelight",
        "hwinfo",
    ],
    "android-storage": [
        "org.gnome.DiskUtility",
        "partitionmanager",
        "btrfs-assistant",
        "gparted",
    ],
    "android-archive": [
        "ark",
        "org.kde.ark",
        "file-roller",
        "xarchiver",
    ],
    "google-security": [
        "kwalletmanager",
        "gcr-viewer",
        "org.freedesktop.MalcontentControl",
        "pinentry",
    ],
    "android-update": [
        "arch-update",
        "cachy-update-blue",
        "org.cachyos.KernelManager",
        "system-software-update",
    ],
    "google-play-games": [
        "org.prismlauncher.PrismLauncher",
        "applications-games",
        "gamepad",
        "lutris",
    ],
    "android-developer": [
        "org.gnome.Meld",
        "CMakeSetup",
        "qdbusviewer",
        "designer",
        "linguist",
        "assistant",
        "waydroid",
    ],
}


REAL_ASSETS = (
    ROOT.parent.parent / "plugin" / "denial_material_you" / "assets" / "icons"
)
PNG_APPS = ROOT / "256x256" / "apps"
PNG_APPS.mkdir(parents=True, exist_ok=True)

REAL_PNG_MAP: dict[str, tuple[str, list[str]]] = {
    "google-chrome": (
        "chrome.png",
        [
            "google-chrome",
            "com.google.Chrome",
            "google-chrome-stable",
            "chromium",
            "dev.opal.Browser",
        ],
    ),
    "google-files": ("files.png", ALIASES["google-files"]),
    "android-settings": ("settings.png", ALIASES["android-settings"]),
    "android-terminal": ("terminal.png", ALIASES["android-terminal"]),
    "google-photos": ("photos.png", ALIASES["google-photos"]),
    "google-calendar": ("calendar.png", ALIASES["google-calendar"]),
    "google-clock": ("clock.png", ALIASES["google-clock"]),
    "google-calculator": ("calculator.png", ALIASES["google-calculator"]),
    "google-play": ("store.png", ALIASES["google-play"]),
    "google-video": ("media.png", ALIASES["google-video"]),
    "youtube-music": ("youtube.png", ALIASES["youtube-music"]),
    "google-camera": ("camera.png", ALIASES["google-camera"]),
    "android-screenshot": ("screenshot.png", ALIASES["android-screenshot"]),
    "google-recorder": ("recorder.png", ALIASES["google-recorder"]),
    "google-messages": ("messages.png", ALIASES["google-messages"]),
    "google-contacts": ("contacts.png", ALIASES["google-contacts"]),
    "google-mail": ("mail.png", ALIASES["google-mail"]),
    "google-maps": ("maps.png", ALIASES["google-maps"]),
    "android-monitor": ("diagnostics.png", ALIASES["android-monitor"]),
    "android-storage": ("drive.png", ALIASES["android-storage"]),
    "android-update": ("update.png", ALIASES["android-update"]),
    "android-developer": ("developer.png", ALIASES["android-developer"]),
}


def main() -> None:
    import shutil

    for p in APPS.glob("*.svg"):
        p.unlink()
    for p in PNG_APPS.glob("*.png"):
        p.unlink()

    png_bases = set(REAL_PNG_MAP.keys())
    png_count = 0
    png_links = 0
    for base, (src_file, aliases) in REAL_PNG_MAP.items():
        src = REAL_ASSETS / src_file
        if not src.exists():
            continue
        dst = PNG_APPS / f"{base}.png"
        shutil.copy2(src, dst)
        png_count += 1
        for name in aliases:
            link = PNG_APPS / f"{name}.png"
            if link == dst:
                continue
            if link.exists() or link.is_symlink():
                link.unlink()
            link.symlink_to(f"{base}.png")
            png_links += 1

    svg_count = 0
    svg_links = 0
    for base, svg in ICONS.items():
        if base in png_bases:
            continue
        (APPS / f"{base}.svg").write_text(svg, encoding="utf-8")
        svg_count += 1
        for name in ALIASES.get(base, []):
            link = APPS / f"{name}.svg"
            if link.exists() or link.is_symlink():
                link.unlink()
            link.symlink_to(f"{base}.svg")
            svg_links += 1

    print(
        f"Generated {png_count} real ChromeOS/Googlebook PNGs (+{png_links} aliases) "
        f"and {svg_count} fallback SVGs (+{svg_links} aliases)"
    )


if __name__ == "__main__":
    main()
