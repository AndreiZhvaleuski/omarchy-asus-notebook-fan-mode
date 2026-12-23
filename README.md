# omarchy-asus-notebook-fan-mode

A read-only ASUS notebook fan boost mode indicator for the [Omarchy](https://omarchy.org)
bar. It reads the laptop's current fan mode, follows <kbd>Fn</kbd>+<kbd>F5</kbd>
when you cycle it, and shows a large vertical OSD with the new mode.

## Features

- Live bar glyph with an optional mode label.
- Popup listing all three modes: Silent, Normal, Overboost.
- Follows <kbd>Fn</kbd>+<kbd>F5</kbd> changes through the kernel's `sysfs_notify`,
  so the bar stays event-driven instead of polling.
- Large vertical OSD with the fan icon above the mode name, on a glassy
  theme-bordered card with Hyprland blur behind it.
- Optional root-installed systemd companion that saves the mode as it changes
  and restores it across reboots, with a popup status footer and one-click
  enable/repair/remove actions.
- English and Russian localization.

## Requirements

- Omarchy with the Omarchy shell.
- An ASUS laptop that exposes the platform fan boost mode at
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
`BarWidget.qml`, `Osd.qml`, `osd-glass.sh`, and `i18n/*.json`) plus installer
data for the popup's enable/repair/uninstall actions (`scripts/install-persist.sh`,
`scripts/uninstall-persist.sh`, `packaging/libexec/asus-fan-mode-persist`, and
the three `packaging/systemd/asus-fan-mode-persist*` units) into
`${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/io.github.andreizhvaleuski.asus-notebook-fan-mode/`,
preserving relative paths and executable modes. The installer data is copied as
data only; `omarchy-shell` never loads it, and root never executes the
plugin-directory copies. It then validates the result and asks the shell to
rescan plugins. When the repository already *is* the live plugin directory (the
case after `omarchy plugin add`), it skips the copy and only validates and
rescans.

### Local development

```bash
make -f scripts/Makefile install            # sync into ~/.config/omarchy/plugins/io.github.andreizhvaleuski.asus-notebook-fan-mode
make -f scripts/Makefile validate           # omarchy plugin validate .
make -f scripts/Makefile look               # render every visual state into preview/
make -f scripts/Makefile install-persist    # install/enable the optional persistence companion (prompts for sudo)
make -f scripts/Makefile uninstall-persist  # remove the companion, preserving saved state
make -f scripts/Makefile test-persist       # run the persistence helper tests
```

`look` writes three previews to the ignored `preview/` directory:
`overboost.png`, `normal.png`, and `silent.png`.

Plugin changes are verified with `validate` and `look`; persistence helper
changes additionally run `test-persist` (plus `bash -n` and optional
`shellcheck`).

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

- **Plugin runtime (QML):** reads
  `/sys/devices/platform/asus-nb-wmi/fan_boost_mode` only; never writes it, and
  never invokes root, `sudo`, or `pkexec`. It installs no daemons, udev rules,
  sudoers entries, or polkit prompts, and has no embedded-controller access.
  <kbd>Fn</kbd>+<kbd>F5</kbd> remains the only runtime way to change modes.
- **Opt-in persistence companion:** the only component permitted to write
  `fan_boost_mode`, and only in its boot-time `restore` action. Its `save`
  action reads the driver and writes only the state file
  `/var/lib/asus-fan-mode-persist/mode`. Its root-owned files are installed
  explicitly by you through the `sudo` installer; the plugin's own status checks
  are read-only.

## Remember the fan mode across reboots (optional)

The plugin itself is read-only. An optional, explicitly installed root-owned
systemd companion remembers the active mode (the saved value `0`, `1`, or `2`)
across reboots. A `systemd.path` unit watches the sysfs attribute and triggers a
save immediately whenever the mode changes; the save helper rereads the
attribute after writing and retries until the saved value matches a stable
current value. A final save at clean shutdown remains as a fallback, and restore
writes the saved mode at boot. Because changes are saved as they happen, a hard
power loss or crash keeps the last saved mode instead of losing a mode change.
On a boot with no saved state, restore is a no-op and leaves the firmware
default in place.

Install, upgrade, or remove it from a repository checkout. Run these
interactively as your user; they prompt for `sudo` as needed:

```bash
./scripts/install-persist.sh                # install or upgrade; or: make -f scripts/Makefile install-persist
./scripts/uninstall-persist.sh              # or: make -f scripts/Makefile uninstall-persist
./scripts/uninstall-persist.sh --purge      # also remove the saved state
```

The installer places four root-owned files:

- helper `packaging/libexec/asus-fan-mode-persist` at
  `/usr/local/libexec/asus-fan-mode-persist` (mode `0755`, `root:root`)
- restore/shutdown-fallback unit `packaging/systemd/asus-fan-mode-persist.service`
  at `/etc/systemd/system/asus-fan-mode-persist.service` (mode `0644`,
  `root:root`)
- save unit `packaging/systemd/asus-fan-mode-persist-save.service` at
  `/etc/systemd/system/asus-fan-mode-persist-save.service` (mode `0644`,
  `root:root`; triggered on demand, not enabled directly)
- watch unit `packaging/systemd/asus-fan-mode-persist-watch.path` at
  `/etc/systemd/system/asus-fan-mode-persist-watch.path` (mode `0644`,
  `root:root`)

and enables and starts `asus-fan-mode-persist.service` and
`asus-fan-mode-persist-watch.path`. The main unit is a `oneshot` service held
active with `RemainAfterExit=yes` so it can also save at shutdown; the watch
path is event-driven through inotify, with no polling and no resident custom
daemon. No udev, polkit, or sudoers changes are made.

Re-running `./scripts/install-persist.sh` upgrades an existing installation in
place: it installs/overwrites the helper and all three units, enables the watch
path, saves the current mode before restarting the services, restarts both
persistent units, and leaves matching state untouched. Saving before the restart
preserves the active session mode even if the old service was stopped, and
seeds state on a fresh install. Re-run the installer when `packaging/` or the
installer changed; it is not needed for QML/i18n-only plugin updates.

Saved state lives at `/var/lib/asus-fan-mode-persist/mode`. Uninstall preserves
it by default; `--purge` removes `/var/lib/asus-fan-mode-persist/`.

### Popup status and actions

The popup footer shows only whether boot persistence is healthy; it does not
repeat the saved mode while everything works, since the highlighted row already
shows the current mode. Its status can be:

- `Off` — neither the main service nor the watch path is enabled/installed.
- `On` — both units are enabled and active, the save helper has not failed, and
  the current mode matches the saved state.
- `Needs attention` — persistence is partially installed, a unit is inactive or
  failed, saving failed, or the current mode does not match the saved state.
  A concise detail line explains the failure, with **Repair persistence…**.
- `Unknown` — the systemd status or saved state could not be read. Offers
  **Check again**, which re-runs the read-only status checks and reloads the
  saved state file (no terminal or `sudo`).

When the title and status do not fit on one line (for example the Russian
`Needs attention` label), the status stacks under the title.

After a mode change, a short 2-second settle window lets the save unit and state
file catch up before a saved-mode mismatch is reported, so cycling modes with
the popup open does not briefly flash `Needs attention`.

The status is checked read-only when the popup opens and at startup, with no
polling. For `Off` and `Needs attention`, when the installer files are present,
the footer offers a one-click **Enable persistence…** or **Repair persistence…**
action. When persistence is installed — including while it needs attention or
its status is unknown — the footer also offers a small secondary **Uninstall
persistence…** text link. Clicking either action opens a visible terminal in
the plugin directory and runs `./scripts/install-persist.sh` or
`./scripts/uninstall-persist.sh` as your user; the script asks for `sudo`
there. The uninstall action preserves saved state, matching
`./scripts/uninstall-persist.sh` without `--purge`. If a script is missing, the
popup shows the equivalent command to run from a repository checkout instead of
a dead action.

Manual runtime-copy installs include the installer and packaging source files
as data so the popup action works. The plugin never executes those copies as
root; only the root-owned copies installed by the installer are used by systemd.

## Fan modes

The kernel attribute uses the following values:

| Value | Mode |
| --- | --- |
| `0` | Normal |
| `1` | Overboost (kernel `overboost`) |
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

Removing the plugin with `omarchy plugin remove ...` removes the plugin
directory, including its copied installer data, and does not remove the optional
persistence companion. If you installed it, remove it separately from a
repository checkout — either before removing the plugin or from a fresh clone:

```bash
./scripts/uninstall-persist.sh
./scripts/uninstall-persist.sh --purge  # also remove /var/lib/asus-fan-mode-persist/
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
