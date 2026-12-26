# Keyd

Mouse button remapping via [keyd](https://github.com/rvaiya/keyd). Gives the Logitech G502 sixteen usable extra keys that every application actually sees.

## Install

```
bash <(curl -fsSL https://raw.githubusercontent.com/JakeFlanagan/Dotfiles/main/Keyd/install.sh)
```

Safe to re-run. Backs up any existing `/etc/keyd/default.conf` with a timestamp before writing.

## The problem this solves

The G502's onboard memory is programmed via G HUB to emit F17-F24 on its eight remappable buttons. Those are real HID usages and the kernel receives them correctly, which `evtest` confirms.

XKB is where it falls apart. `xkeyboard-config`'s `symbols/inet` overloads part of the F13-F24 range with media-key symbols, because a lot of laptop keyboards emit high F-key scancodes for keys physically labelled something else. So:

| Key | What XKB resolves it to |
| --- | --- |
| F17 | `XF86Launch8` |
| F18 | `XF86Launch9` |
| F20 | `XF86AudioMicMute` |
| F21 | `XF86TouchpadToggle` |
| F23 | passes through fine |
| F24 | passes through fine |

Anything reading evdev scancodes directly (most SDL games) sees the correct F-key. Anything reading XKB keysyms (GTK, Qt, Electron, the desktop itself) gets the media key. Hence a mouse button muting the microphone.

keyd sits below XKB and rewrites the keycode before XKB ever sees it. Numpad codes are unclaimed, so they resolve cleanly on both paths. It also means this works identically on Wayland, X11 and a bare VT.

Fixing XKB directly is possible but fiddly, gets rebuilt on `xkeyboard-config` updates, and a broken keymap takes the login screen with it.

## Mapping

| Button | Plain | Holding left Ctrl |
| --- | --- | --- |
| 1 | `kp1` | `kpplus` |
| 2 | `kp2` | `kpminus` |
| 3 | `kp3` | `kp0` |
| 4 | `kp4` | `kpasterisk` |
| 5 | `kp5` | `kpslash` |
| 6 | `kp6` | `kpcomma` |
| 7 | `kp7` | `kpdot` |
| 8 | `kp8` | `kpequal` |

The shift layer is declared `[mshift:C]` on left Ctrl, so it still behaves as Control. Ctrl+C, Ctrl+V and any in-game Ctrl binds keep working. Alt and Shift are left alone, so Shift+numpad binds work in games (this also needs the `numpad:mac` XKB option, see below). Only these eight keys are overridden while it is held.

`kpcomma` does not exist on UK or US numpads, so some applications may not recognise it. `kpequal` is deliberately chosen for being real but almost never default-bound.

## Mouse control for tiling

With a modifier held, the wheel sends Up/Down with the same modifiers, so any desktop shortcut on those arrows works from the wheel too.

| Hold | Do | Sends |
| --- | --- | --- |
| Ctrl | wheel | Ctrl+Up/Down |
| Ctrl | PageUp/PageDown | Ctrl+wheel (zoom in apps) |
| Ctrl+Shift | wheel | Ctrl+Shift+Up/Down |
| Ctrl+Alt | wheel | Ctrl+Alt+Up/Down |
| Ctrl+Alt | left or right drag | Super+drag |
| Super+Shift | wheel | Super+Shift+Up/Down |

KWin only accepts Super or Alt on its own as the window drag modifier, so with it set to Super, Ctrl+Alt+drag moves (left) or resizes (right) a window.

This takes Ctrl+wheel zoom and Ctrl+PageUp/PageDown tab switching away from every application, games included. Like the Ctrl layer, it needs the keyboard attached when the installer runs, and keyd 2.6 or newer.

## Num Lock

Numpad keys resolve differently depending on Num Lock state: `kp1` with it on, `KP_End` with it off. Pick a state, leave it there, and bind in-game with it set that way.

## Hardware

Defaults are hardcoded but overridable:

```
MOUSE_IDS="046d:4082 046d:c08b" KBD_ID=046d:c33f bash <(curl -fsSL .../install.sh)
```

| Variable | Default | Device |
| --- | --- | --- |
| `MOUSE_IDS` | `046d:407f 046d:c08d` | Logitech G502 LIGHTSPEED (receiver, cable) |
| `KBD_ID` | `046d:c336` | Logitech G213 |

The G502 LIGHTSPEED reports a different ID depending on how it is connected: `407f` through the wireless receiver and `c08d` over the USB cable. Both are listed so the remap keeps working when you plug it in or unplug it. `MOUSE_IDS` is space-separated, so add more if your model differs.

The keyboard is only needed for the Ctrl shift layer. If it is not attached the installer skips that layer and the eight base bindings still work.

Find an ID with `sudo keyd monitor` and press a key on the device.

## Distro support

| Distro | Source |
| --- | --- |
| Fedora | `alternateved/keyd` COPR |
| Debian 13+ / Ubuntu 25.04+ | official archives |
| Older Ubuntu | `ppa:keyd-team/ppa` |
| Arch | `extra` |
| openSUSE | official |
| Void | official |
| Anything else | built from source |

## Troubleshooting

Verify what is actually being emitted:

```
sudo keyd monitor
```

Stop it:

```
sudo systemctl stop keyd
```

If a bad config ever leaves the keyboard unusable, the panic sequence is **backspace + escape + enter**, which forces keyd to terminate.

## Shift + numpad in games

By default XKB turns Shift+keypad into navigation keys (Shift+KP1 becomes End, Shift+KP2 becomes Down, and so on), so a game sees Shift+End instead of Shift+Num1. The XKB option `numpad:mac` makes the keypad always send digits, whatever Shift and Num Lock are doing. On KDE: System Settings > Keyboard > Key Bindings > "Numeric keypad layout selection" > "Numeric keypad always enters digits (as in macOS)", then Apply. Editing `~/.config/kxkbrc` by hand saves the option but KWin does not pick it up until you Apply in System Settings or log in again. The trade-off is that the keyboard's own numpad no longer works as arrow keys with Num Lock off.
