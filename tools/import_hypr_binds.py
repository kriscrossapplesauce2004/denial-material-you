#!/usr/bin/env python3
"""Import the active Hyprland keybinds into Denial's shortcuts.json.

Reads the bind files hyprland.lua actually requires (dms/binds.lua, then
dms/binds-user.lua, so user overrides and unbinds win), maps each one to a
Denial built-in action, the Material You launcher action, or a command, and
merges them over Denial's current shortcuts: a Hyprland bind replaces any
Denial shortcut on the same keys; Denial shortcuts on other keys stay.

Usage: import_hypr_binds.py [--write]   (without --write it only reports)
"""
import json
import os
import re
import shutil
import sys
import time

HOME = os.path.expanduser("~")
HYPR = os.path.join(HOME, ".config/hypr")
BIND_FILES = ["dms/binds.lua", "dms/binds-user.lua"]
TARGET = os.path.join(
    os.environ.get("XDG_CONFIG_HOME", os.path.join(HOME, ".config")),
    "denial/shortcuts.json",
)
LAUNCHER = {"type": "pluginAction", "id": "denial_material_you.openApps"}

MODS = {"SUPER": "Super", "CTRL": "Ctrl", "CONTROL": "Ctrl", "ALT": "Alt",
        "SHIFT": "Shift"}
# Hyprland key name -> Denial canonical key name.
KEYS = {
    "left": "Left", "right": "Right", "up": "Up", "down": "Down",
    "space": "Space", "tab": "Tab", "return": "Enter", "home": "Home",
    "end": "End", "page_down": "PageDown", "page_up": "PageUp",
    "comma": "Comma", "slash": "Slash", "minus": "Minus", "equal": "Equal",
    "bracketleft": "BracketLeft", "bracketright": "BracketRight",
    "delete": "Delete", "escape": "Escape", "print": "PrintScreen",
    "xf86audioraisevolume": "VolumeUp", "xf86audiolowervolume": "VolumeDown",
    "xf86audiomute": "VolumeMute", "xf86monbrightnessup": "BrightnessUp",
    "xf86monbrightnessdown": "BrightnessDown",
    "xf86audioplay": "PlayPause", "xf86audioprev": "PreviousTrack",
    "xf86audionext": "NextTrack", "xf86audiostop": "StopMedia",
    # xkb keycodes 20 and 21 are the minus and equal keys.
    "code:20": "Minus", "code:21": "Equal",
}


def act(name):
    return {"type": "denialAction", "action": name}


def sh(command):
    return {"type": "spawnSh", "command": command}


def key_name(spec):
    parts = [p.strip() for p in spec.split("+")]
    mods, key = parts[:-1], parts[-1]
    out = []
    for m in mods:
        if m.upper() not in MODS:
            return None
        out.append(MODS[m.upper()])
    if key.upper() == "SUPER_L" and out == ["Super"]:
        return "Super"  # a tap of the Super key on its own
    k = key.lower()
    if k.startswith("mouse"):
        return None  # Denial shortcuts take no mouse buttons or wheel
    if k in KEYS:
        name = KEYS[k]
    elif re.fullmatch(r"[a-z0-9]", k):
        name = k.upper()
    elif re.fullmatch(r"f\d{1,2}", k):
        name = k.upper()
    else:
        return None
    order = ["Super", "Ctrl", "Alt", "Shift"]
    out.sort(key=order.index)
    return "+".join(out + [name])


def target_for(dispatch):
    """Map a Hyprland dispatcher call to a Denial target, or (None, why)."""
    d = dispatch.strip()
    m = re.match(r'hl\.dsp\.exec_cmd\((?:"(.*)"|\[\[(.*)\]\])\)$', d)
    if m:
        cmd = m.group(1) if m.group(1) is not None else m.group(2)
        return exec_target(cmd)
    simple = {
        "hl.dsp.window.close()": act("closeWindow"),
        "hl.dsp.window.kill()": act("closeWindow"),
        "hl.dsp.exit()": act("shutdown"),
        'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })':
            act("toggleMaximize"),
        'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })':
            act("toggleFullscreen"),
    }
    if d in simple:
        return simple[d], None
    m = re.match(r'hl\.dsp\.focus\(\{ direction = "([ludr])" \}\)$', d)
    if m:
        return act("focus" + {"l": "Left", "r": "Right", "u": "Up",
                              "d": "Down"}[m.group(1)]), None
    m = re.match(r'hl\.dsp\.window\.move\(\{ direction = "([ludr])" \}\)$', d)
    if m:
        return act("swap" + {"l": "Left", "r": "Right", "u": "Up",
                             "d": "Down"}[m.group(1)]), None
    m = re.match(r'hl\.dsp\.focus\(\{ workspace = "(e[+-]1|\d)" \}\)$', d)
    if m:
        w = m.group(1)
        if w == "e+1":
            return act("nextWorkspace"), None
        if w == "e-1":
            return act("previousWorkspace"), None
        return act(f"switchWorkspace{w}"), None
    m = re.match(r'hl\.dsp\.window\.move\(\{ workspace = "(e[+-]1|\d)" \}\)$', d)
    if m:
        w = m.group(1)
        if w == "e+1":
            return act("moveToNextWorkspace"), None
        if w == "e-1":
            return act("moveToPreviousWorkspace"), None
        return act(f"moveToWorkspace{w}"), None
    m = re.match(r'hl\.dsp\.window\.resize\(\{ x = (-?\d+), y = (-?\d+), relative = true \}\)$', d)
    if m:
        x, y = int(m.group(1)), int(m.group(2))
        if x and not y:
            return act("resizeGrowWidth" if x > 0 else "resizeShrinkWidth"), None
        if y and not x:
            return act("resizeGrowHeight" if y > 0 else "resizeShrinkHeight"), None
    return None, "Denial has no matching action"


def exec_target(cmd):
    c = cmd.strip()
    dms = {
        "dms ipc call spotlight toggle": LAUNCHER,
        "dms ipc call spotlight-bar toggle": LAUNCHER,
        "dms ipc call clipboard toggle": act("openClipboard"),
        "dms ipc call settings focusOrToggle": act("openSettings"),
        "dms ipc call notifications toggle": act("openDashboard"),
        "dms ipc call hypr toggleOverview": act("openOverview"),
        "dms ipc call lock lock": act("lockScreen"),
        "dms ipc call audio increment 3": act("volumeUp"),
        "dms ipc call audio decrement 3": act("volumeDown"),
        "dms ipc call audio mute": act("volumeMute"),
        "dms ipc call audio micmute":
            sh("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
        "dms ipc call mpris playPause": sh("playerctl play-pause"),
        "dms ipc call mpris previous": sh("playerctl previous"),
        "dms ipc call mpris next": sh("playerctl next"),
        "dms ipc call mpris increment 3": sh("playerctl volume 0.03+"),
        "dms ipc call mpris decrement 3": sh("playerctl volume 0.03-"),
        'dms ipc call brightness increment 5 ""': act("brightnessUp"),
        'dms ipc call brightness decrement 5 ""': act("brightnessDown"),
    }
    if c in dms:
        return dms[c], None
    if c in ("dms screenshot full", "dms screenshot"):
        return sh("rishot monitor"), None
    if c == "dms screenshot window":
        return sh("rishot"), None  # region mode also grabs a clicked window
    if c.startswith("dms "):
        return None, "a DankMaterialShell panel, which does not run in Denial"
    return sh(c), None


def parse():
    binds = {}  # Denial key -> (target, source line)
    skipped = []
    for rel in BIND_FILES:
        path = os.path.join(HYPR, rel)
        for line in open(path, encoding="utf-8"):
            line = line.strip()
            if line.startswith("--"):
                continue
            m = re.match(r'hl\.unbind\("([^"]+)"\)', line)
            if m:
                k = key_name(m.group(1))
                binds.pop(k, None)
                continue
            m = re.match(r'hl\.bind\("([^"]+)",\s*(.*?)(?:,\s*\{[^{}]*\})?\)$', line)
            if m:
                spec, dispatch = m.group(1), m.group(2)
                k = key_name(spec)
                if k is None:
                    skipped.append((spec, "Denial shortcuts take no mouse or this key"))
                    continue
                target, why = target_for(dispatch)
                if target is None:
                    skipped.append((spec, why))
                    continue
                binds[k] = target
                continue
            if line.startswith("hl.gesture("):
                if 'fingers = 3' in line and '"horizontal"' in line and '"workspace"' in line:
                    binds["ThreeFingerSwipeLeft"] = act("nextWorkspace")
                    binds["ThreeFingerSwipeRight"] = act("previousWorkspace")
                else:
                    skipped.append((line, "gesture with no matching action"))
    # rishot is the screenshot tool everywhere, including Denial's own
    # screenshot key, which would otherwise open Denial's region capture.
    binds.setdefault("Super+Shift+S", sh("rishot"))
    if binds.get("Super+Shift+S") == act("captureRegion"):
        binds["Super+Shift+S"] = sh("rishot")
    return binds, skipped


def main():
    write = "--write" in sys.argv
    binds, skipped = parse()
    doc = json.load(open(TARGET, encoding="utf-8"))
    current = doc["shortcuts"]
    kept, replaced = [], []
    for s in current:
        if s["shortcut"] in binds:
            replaced.append(s)
        elif s["target"] == {"type": "pluginAction",
                             "id": "denial_launcher.openApplications"}:
            replaced.append(s)  # that plugin is no longer selected
        else:
            kept.append(s)
    imported = [{"shortcut": k, "target": t} for k, t in binds.items()]
    doc["shortcuts"] = imported + kept
    doc["revision"] = int(doc.get("revision", 0)) + 1

    print(f"Imported {len(imported)} binds from Hyprland.")
    for s in replaced:
        new = binds.get(s["shortcut"])
        print(f"  replaced {s['shortcut']}: {describe(s['target'])}"
              f" -> {describe(new) if new else '(removed)'}")
    print(f"Kept {len(kept)} Denial shortcuts on keys Hyprland does not use.")
    print(f"Skipped {len(skipped)}:")
    for spec, why in skipped:
        print(f"  {spec}: {why}")
    if not write:
        print("\nDry run. Pass --write to save.")
        return
    backup = f"{TARGET}.bak-before-hypr-import-{time.strftime('%Y%m%d-%H%M%S')}"
    shutil.copy2(TARGET, backup)
    tmp = TARGET + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(doc, f, indent=2)
        f.write("\n")
    os.replace(tmp, TARGET)
    print(f"\nSaved. Backup: {backup}")


def describe(t):
    if t is None:
        return "-"
    return t.get("action") or t.get("id") or t.get("command")


if __name__ == "__main__":
    main()
