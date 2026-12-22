# Denial patches

The plugin can only change what Denial's plugin SDK exposes. These patches
change Denial's own desktop for the rest. They are made against Denial commit
`15b033b` and don't depend on each other, so apply the ones you want, in any
order, from the root of a Denial checkout, then rebuild Denial's desktop:

```bash
git apply /path/to/denial-material-you/patches/*.patch
```

| Patch | What it does |
| --- | --- |
| `denial-desktop-googlebook-phone.patch` | Phone mode in the Googlebook style: quick settings with an Edit tiles page, a Volume page, volume and brightness popups, notifications, power menu, folders, app drawer and lock PIN, tinted by the wallpaper. The shade is Denial's own glass or blur, as set in Settings, with the tiles straight on it; the rest is solid. Its tiles are Denial's and the ones plugins add. A tile's icon switches it and its name opens a page with its settings in the tiles' place. Notifications in the shade unfold from under the clock and join into one stack, with silent ones under their own heading, a button that copies a login code, and Do not disturb, Clear all and settings at the end, and an unedited tile layout fills its last row. Also restyles the desktop's volume, brightness and notification popups. |
| `denial-desktop-app-widgets.patch` | Lets app widgets placed on the desktop take clicks. Without it they show but can't be used, and phone mode's home can make the desktop's widgets go away. |
| `denial-desktop-googlebook-lockscreen.patch` | The Googlebook desktop lock screen. |
| `denial-desktop-plugin-frame-corners.patch` | Window frames drawn by a plugin follow Denial's window rounding setting. |
| `denial-desktop-window-frame-scoping.patch` | Hides a plugin's title bars in the tiling and scrolling layouts, and when window frames are off. |

App widgets come from Denial's widget providers, such as Droidloom for Android
apps. Right-click the taskbar and pick "Desktop widgets…" to add them.

If you applied an older copy of a patch, undo that copy before applying the new
one: `git apply -R` with the old file, which is in this repository's history.

Volume and brightness popups moved on the desktop in Settings, under Overlays,
keep the older horizontal card. At their default place they follow the
Googlebook: volume at the right edge, brightness at the top.
