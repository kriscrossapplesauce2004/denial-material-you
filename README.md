# Denial Material You

A Googlebook look for the [Denial](https://denialwm.org) desktop, colored by
your wallpaper: top bar, taskbar, launcher, quick settings, notifications,
desktop icons and widgets.

## Install or update

The same line does both. Run it as yourself, on a machine that has Denial:

```bash
curl -fsSL https://raw.githubusercontent.com/kriscrossapplesauce2004/denial-material-you/master/install.sh | bash
```

It adds the plugin through Denial's plugin manager, turns off the bar it
replaces, rebuilds the desktop and switches to it. Your apps stay open and your
settings stay as they are. If the build fails, the desktop you had keeps
running.

With the Google icon theme and the Googlebook wallpapers (about 170 MB, from
Google Drive):

```bash
curl -fsSL https://raw.githubusercontent.com/kriscrossapplesauce2004/denial-material-you/master/install.sh | bash -s -- --all
```

To go back to Denial's own bar:

```bash
curl -fsSL https://raw.githubusercontent.com/kriscrossapplesauce2004/denial-material-you/master/install.sh | bash -s -- --remove
```

`--help` lists the other options.

## Phone mode

The phone's shade, tiles, notifications and popups are part of Denial itself,
which a plugin can't replace. They are patches for a Denial you build yourself:
see [patches](patches/README.md). The installer doesn't touch them.

## Live pills

The top bar shows what is going on as small rings. Click one for the details
and buttons; right-click one, or the clock, to pick which kinds show.

| Pill | Where it comes from |
| --- | --- |
| Downloads | Firefox, Chromium and their relatives, from the files in your downloads folder. Chromium's sizes need `sqlite3`; without it the ring turns instead of filling. |
| Copies and jobs | KDE apps such as Dolphin and Ark, apps that put a progress bar on their icon, and notifications with a progress value |
| Timers | Type `timer 10m pasta` in the launcher |
| USB drives | Drives you plug in, with an eject button (needs `udisks2`) |
| Microphone | Which app is listening, with a mute button |
| Memory | Only when it is nearly full, with the program that uses the most |

Your own scripts can have a ring too:

```bash
notify-send -h int:value:40 "Rendering"
```
