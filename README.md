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

If the plugin is installed from a local folder, the installer asks before it
switches to the published version. The folder itself is not changed. To switch
without being asked:

```bash
curl -fsSL https://raw.githubusercontent.com/kriscrossapplesauce2004/denial-material-you/master/install.sh | bash -s -- --replace
```

## Try it out

After installing, these are worth trying:

- **Download a large file.** A ring in the top bar fills up as it goes and ends
  in a tick. Click it for the details.
- **Type `timer 1m tea` in the launcher.** It counts down in the top bar.
- **Open quick settings.** On a wide tile the icon switches it, and the rest
  opens a page with its settings. Right-click or hold a small tile for the same
  page.
- **Point at an app on the taskbar** to see its windows live. Point at one to look at it,
  click it to go there, or close it from there.
- **Use the right-click menus.** The desktop, its icons, the taskbar and the clock all
  have menus.
- **Change your wallpaper.** Everything takes its color from it.
- **Ask the launcher's assistant.** It is off until you set it up. It can use the
  Claude Code you already have, with its own sign-in, a Claude API key, or a model
  on your own computer, such as one from Ollama.
- **Use your desktop from Claude Code.** In the assistant's settings, *Connect Claude
  Code* adds the desktop as an MCP server, so a session in a terminal can open apps,
  move between windows and change quick settings. It asks on screen before anything
  private.

Your choices are kept in `~/.config/denial/material-you.toml`.

## If something goes wrong

See why a build failed:

```bash
denial-plugins status
```

Go back to the plugins you had before:

```bash
denial-plugins undo
```

To turn it all off and go back to Denial's own look:

```bash
curl -fsSL https://raw.githubusercontent.com/kriscrossapplesauce2004/denial-material-you/master/install.sh | bash -s -- --remove
```

`--help` lists the other options.

## Phone mode

The phone gets the look too, and you don't build Denial from source. Run the
same install line on the phone: it sees that Denial runs in phone mode there
and adds the phone's part by itself.

Denial's desktop and phone mode are a plugin themselves, `denial_desktop`. The
installer swaps it for `denial_desktop_material_you`, a copy with this
repository's changes. The phone compiles the plugins itself, which can take a
few minutes.

The copy is made from one version of Denial. If yours doesn't build it, the
installer goes back to Denial's own phone mode and keeps the rest of the look.
A newer Denial can also have phone features the copy lacks until this
repository catches up.

Two options overrule what it finds, and later runs remember them:

- `--no-phone` keeps Denial's own phone mode.
- `--phone` adds the part on a computer as well. There it restyles the volume,
  brightness and notification popups and the lock screen, and lets you click app
  widgets on the desktop.

Denial needs its package `denial-plugin-manager` for this, which it publishes
for ARM64 on Pacman, APT and DNF. Its Alpine packages are x86-64 only.

What you get:

- a shade on Denial's own glass, tinted by the wallpaper, with pages of tiles
  that include the ones from your plugins
- tiles that look and behave like Android 16's, on, off and unavailable
- notifications grouped by app, silent ones apart, and a button that copies a
  login code
- Googlebook-style volume and brightness popups, power menu, app drawer and
  lock PIN
- notifications you can snooze, and a list of the last ones you cleared
- a drawer with recently used apps on top, whose search also finds settings and
  app shortcuts, forgives a typo and does sums and conversions
- one icon shape for all apps, dots for unread notifications, and Close all in
  recents
- a keyboard laid out like Gboard: Android's symbol pages, held keys for digits
  and accents, emoji with search, clipboard, text editing keys, a number pad,
  one-handed mode and a choice of height. Slide on the space bar to move the
  cursor and from Backspace to delete words
- autocorrect of its own: it reads the words before the one you type, suggests
  the next one, sends a touch between two letters to the likelier letter and
  learns the words you use, on the phone only. Its strength and the rest are
  under Tools > Autocorrect on the keyboard
- a preview of the screenshot you just took

### With a monitor

Plug one in and the phone offers to act as its trackpad and keyboard: tap, two
fingers to scroll and right-click, three to switch workspaces. Apps move between
phone and monitor from recents, the trackpad and the taskbar's phone button, and
the last one comes back when you unplug. The Desktop tile's page has the
monitor's size and a switch to turn it off. Notifications stay on the screen
they arrived on.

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
