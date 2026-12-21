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
| `denial-desktop-googlebook-phone.patch` | Phone mode in the Googlebook style: quick settings, volume, notifications, app drawer and lock PIN, solid instead of glass. Also restyles the desktop's volume and notification popups. |
| `denial-desktop-app-widgets.patch` | Lets app widgets placed on the desktop take clicks. Without it they show but can't be used, and phone mode's home can make the desktop's widgets go away. |
| `denial-desktop-googlebook-lockscreen.patch` | The Googlebook desktop lock screen. |
| `denial-desktop-plugin-frame-corners.patch` | Window frames drawn by a plugin follow Denial's window rounding setting. |
| `denial-desktop-window-frame-scoping.patch` | Hides a plugin's title bars in the tiling and scrolling layouts, and when window frames are off. |

App widgets come from Denial's widget providers, such as Droidloom for Android
apps. Right-click the taskbar and pick "Desktop widgets…" to add them.
