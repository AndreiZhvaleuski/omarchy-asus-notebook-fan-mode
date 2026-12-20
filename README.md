# omarchy-asus-notebook-fan-mode

A read-only ASUS notebook fan-profile indicator for the [Omarchy](https://omarchy.org)
bar. It reads the laptop's current fan mode, follows <kbd>Fn</kbd>+<kbd>F5</kbd>
when you cycle it, and shows a large vertical OSD with the new mode.

## Features

- Live bar glyph with an optional mode label.
- Popup listing all three modes: Silent, Balanced, Turbo.
- Follows <kbd>Fn</kbd>+<kbd>F5</kbd> changes through the kernel's `sysfs_notify`,
  so the bar stays event-driven instead of polling.
- Large vertical OSD with the fan icon above the mode name, on a glassy
  theme-bordered card with Hyprland blur behind it.
- English and Russian localization.

## Requirements

- Omarchy with the Omarchy shell.
- An ASUS laptop that exposes the platform fan profile at
  `/sys/devices/platform/asus-nb-wmi/fan_boost_mode`.

Tested on an ASUS TUF Gaming FX504GE. Other ASUS models whose `asus-nb-wmi`
driver provides the same attribute should work as well.

## Install

### From GitHub

```bash
omarchy plugin add https://github.com/AndreiZhvaleuski/omarchy-asus-notebook-fan-mode.git --enable
```

Then place the widget after Power in the right section of the bar:

```bash
omarchy bar move io.github.andreizhvaleuski.asus-notebook-fan-mode --section right --after omarchy.power
```

### Manual install

Clone the repository anywhere and run the installer:

```bash
git clone https://github.com/AndreiZhvaleuski/omarchy-asus-notebook-fan-mode.git
cd omarchy-asus-notebook-fan-mode
./scripts/install.sh
omarchy plugin enable io.github.andreizhvaleuski.asus-notebook-fan-mode
omarchy bar move io.github.andreizhvaleuski.asus-notebook-fan-mode --section right --after omarchy.power
```

`scripts/install.sh` copies only the runtime files (`manifest.json`,
`BarWidget.qml`, `Osd.qml`, `osd-glass.sh`, and `i18n/*.json`) into
`${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/io.github.andreizhvaleuski.asus-notebook-fan-mode/`,
validates the result, and asks the shell to rescan plugins. When the repository already
*is* the live plugin directory (the case after `omarchy plugin add`), it skips
the copy and only validates and rescans.

### Local development

```bash
make -f scripts/Makefile install    # sync into ~/.config/omarchy/plugins/io.github.andreizhvaleuski.asus-notebook-fan-mode
make -f scripts/Makefile validate   # omarchy plugin validate .
make -f scripts/Makefile look       # render every visual state into preview/
```

`look` writes three previews to the ignored `preview/` directory:
`turbo.png`, `balanced.png`, and `silent.png`.

## Configuration

Settings live on the bar widget and can be changed with `omarchy bar set`.

### `showLabel`

| Type | Default |
| --- | --- |
| boolean | `false` |

The mode label is hidden by default, leaving just the fan glyph. Set it to
`true` to show the mode name next to the icon on horizontal bars; vertical bars
stay icon-only.

```bash
omarchy bar set io.github.andreizhvaleuski.asus-notebook-fan-mode showLabel true --json
```

## How the glass works

The OSD card uses a translucent `Commons.Color.popups.background` capped at
alpha `0.35` and a `Border.surfaceSpec("popups", "border", ...)` border, so it
follows the theme's popup border color and width. Omarchy's glassy surfaces
also rely on Hyprland layer blur, and layer rules have to exist before the
surface is drawn. Once the first valid fan mode is read, the plugin ensures one
toggle file of its own exists (machines without the attribute never create it):

```
~/.local/state/omarchy/toggles/hypr/io-github-andreizhvaleuski-asus-notebook-fan-mode-osd-glassy.lua
```

That file enables the shared Omarchy glass helper and a blur rule for the
`io-github-andreizhvaleuski-asus-notebook-fan-mode-osd` layer namespace. The
toggle is created atomically under a lock, and the plugin calls
`omarchy-restart-hyprctl` only when the toggle is first created, so subsequent
shell starts do not reload Hyprland.

Nothing under `/usr/share/omarchy` or `~/.config/hypr` is edited.

## Safety

- Reads `/sys/devices/platform/asus-nb-wmi/fan_boost_mode` only; never writes
  it.
- <kbd>Fn</kbd>+<kbd>F5</kbd> remains the only way to change modes.
- No root, `sudo`, udev rules, sudoers entries, polkit prompts, daemons, or
  embedded-controller access.

## Fan modes

The kernel attribute uses the following values:

| Value | Mode |
| --- | --- |
| `0` | Balanced |
| `1` | Turbo (kernel `overboost`) |
| `2` | Silent |

Anything else, or a missing file, is treated as unknown and hides the widget.

## Languages

English and Russian are included. The plugin follows Omarchy's language
setting, so the bar tooltip, popup, and OSD use the same language as the rest
of the desktop.

## Naming

Omarchy reserves the `omarchy.*` plugin id prefix for first-party plugins, so
this plugin uses the id `io.github.andreizhvaleuski.asus-notebook-fan-mode`. The
repository keeps the `omarchy-<name>` convention and is named
`omarchy-asus-notebook-fan-mode`.

## Uninstall

```bash
omarchy plugin remove io.github.andreizhvaleuski.asus-notebook-fan-mode
```

The glass toggle file is left in place so a reinstall keeps it; to remove it
manually:

```bash
rm -f ~/.local/state/omarchy/toggles/hypr/io-github-andreizhvaleuski-asus-notebook-fan-mode-osd-glassy.lua
omarchy-restart-hyprctl
```

## Disclaimer

Not affiliated with ASUS or with the Omarchy project. ASUS and TUF Gaming are
trademarks of ASUSTeK Computer Inc.; Omarchy is a project of its respective
authors.
