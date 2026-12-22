# Denial patches

These change Denial's own desktop, `denial_desktop`, where Denial's plugin SDK
has no way in. You don't need to apply them: the installer uses
[`denial_desktop_material_you`](../plugin/denial_desktop_material_you), which is
that desktop with all of them in it, on phones and wherever you ask for it.

They are here for building Denial yourself, and as the source of that plugin.
They are made against the Denial commit in [`BASE`](BASE).
`denial-desktop-googlebook-phone.patch` goes on top of all the others. Without
it they don't depend on each other. Apply them from the root of a Denial
checkout, then rebuild Denial's desktop:

```bash
git apply /path/to/denial-material-you/patches/denial-desktop-{app-widgets,googlebook-lockscreen,plugin-frame-corners,window-frame-scoping,googlebook-phone}.patch
```

| Patch | What it does |
| --- | --- |
| `denial-desktop-app-widgets.patch` | Lets app widgets placed on the desktop take clicks. Without it they show but can't be used, and phone mode's home can make the desktop's widgets go away. |
| `denial-desktop-googlebook-lockscreen.patch` | The Googlebook desktop lock screen. |
| `denial-desktop-plugin-frame-corners.patch` | Window frames drawn by a plugin follow Denial's window rounding setting. |
| `denial-desktop-window-frame-scoping.patch` | Hides a plugin's title bars in the tiling and scrolling layouts, and when window frames are off. |
| `denial-desktop-googlebook-phone.patch` | Phone mode in the Googlebook style: quick settings with an Edit tiles page, a Volume page, volume and brightness popups, notifications, power menu, folders, app drawer and lock PIN, tinted by the wallpaper. The shade is Denial's own glass or blur, as set in Settings, with the tiles straight on it; the rest is solid. Its tiles are Denial's and the ones plugins add. A tile's icon switches it and its name opens a page with its settings in the tiles' place. Notifications in the shade unfold from under the clock and join into one stack, with silent ones under their own heading, a button that copies a login code, and Do not disturb, Clear all and settings at the end, and an unedited tile layout fills its last row. Also restyles the desktop's volume, brightness and notification popups. It also redoes home, the drawer and its search, recents, the lock's PIN pad, the first setup and the on-screen keyboard, and connects phone and monitor with a trackpad and buttons that move apps between them. |

App widgets come from Denial's widget providers, such as Droidloom for Android
apps. Right-click the taskbar and pick "Desktop widgets…" to add them.

If you applied an older copy of a patch, undo that copy before applying the new
one: `git apply -R` with the old file, which is in this repository's history.

Volume and brightness popups moved on the desktop in Settings, under Overlays,
keep the older horizontal card. At their default place they follow the
Googlebook: volume at the right edge, brightness at the top.

## Updating the plugin

After changing a patch, or to move to a newer Denial, write the plugin again
from a Denial checkout. Without a commit it uses the one in `BASE`:

```bash
tools/build-desktop-plugin /path/to/denial
```
