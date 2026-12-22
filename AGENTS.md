# AGENTS.md

Omarchy bar-widget/panel plugin (QML/Quickshell) that read-only displays the ASUS fan profile from `/sys/devices/platform/asus-nb-wmi/fan_boost_mode`, with an optional root-installed systemd persistence companion under `packaging/`.

## Commands

```bash
make -f scripts/Makefile validate          # omarchy plugin validate .
make -f scripts/Makefile install           # sync runtime files to ~/.config/omarchy/plugins/<id> and rescan shell
make -f scripts/Makefile look              # render preview/{overboost,balanced,silent}.png via `omarchy agent look plugin`
make -f scripts/Makefile install-persist   # install/enable optional root-owned persistence companion (interactive, prompts for sudo)
make -f scripts/Makefile uninstall-persist # remove companion and unit, preserving saved state
make -f scripts/Makefile test-persist      # run plain-bash tests for packaging/libexec/asus-fan-mode-persist
```

Plugin changes are verified with `validate` and `look`; persistence helper changes additionally run `make -f scripts/Makefile test-persist` (plus `bash -n` and optional `shellcheck`).

## Non-obvious constraints

- Plugin id is `io.github.andreizhvaleuski.asus-notebook-fan-mode` (first-party `omarchy.*` ids are reserved). Keep it, the OSD layer namespace `io-github-andreizhvaleuski-asus-notebook-fan-mode-osd` (`Osd.qml` + `osd-glass.sh`), and the glass-toggle filename `io-github-andreizhvaleuski-asus-notebook-fan-mode-osd-glassy.lua` consistent across files.
- `scripts/install.sh` copies an explicit `runtime_files` list, including `scripts/install-persist.sh`, `scripts/uninstall-persist.sh`, `packaging/libexec/asus-fan-mode-persist`, and the three `packaging/systemd/asus-fan-mode-persist*` units as installer data for the popup actions (never loaded by `omarchy-shell`; root never executes plugin-directory copies). Any new runtime file (QML, script, `i18n/*.json`, installer data) must also be added there and to the README install list.
- Read-only boundary: QML/plugin runtime never writes `fan_boost_mode` and never invokes root/`sudo`/`pkexec`; Fn+F5 is the only runtime switch. The optional root-owned companion under `packaging/` is the only permitted writer: `restore` writes the attribute at boot; `save` reads the driver and writes only `/var/lib/asus-fan-mode-persist/mode`. Mode changes are saved immediately by the path-triggered save unit, and `ExecStop=save` remains a final shutdown fallback; helper `save` reports failure with a non-zero exit.
- Persistence files and paths: helper `packaging/libexec/asus-fan-mode-persist` is installed root-owned `0755` at `/usr/local/libexec/asus-fan-mode-persist`; main unit `packaging/systemd/asus-fan-mode-persist.service` at `/etc/systemd/system/asus-fan-mode-persist.service` (restore at boot, shutdown save fallback); save unit `packaging/systemd/asus-fan-mode-persist-save.service` at `/etc/systemd/system/asus-fan-mode-persist-save.service` (triggered, not enabled directly, rate limiting disabled); watch unit `packaging/systemd/asus-fan-mode-persist-watch.path` at `/etc/systemd/system/asus-fan-mode-persist-watch.path` (`PathModified=` on the sysfs attribute, trigger limits disabled); state dir `/var/lib/asus-fan-mode-persist/`, state file `/var/lib/asus-fan-mode-persist/mode`. Root must copy them to those root-owned locations rather than execute them from the user-writable plugin directory. Runtime copies in the plugin dir are installer data for the popup actions only and are never loaded by `omarchy-shell`; never run plugin-directory copies as root. The installer must upgrade an existing 1.1.x/1.2.x install in place: overwrite helper/units, enable the watch path, save the current mode before restarting the services (preserving it even if the old service was stopped), restart both persistent units, and seed state only when needed.
- Mode naming: use the kernel's `overboost` name everywhere (UI, i18n keys, docs, preview filenames). Mode mapping: `0` Balanced, `1` Overboost, `2` Silent, anything else/missing hides the widget. Keep `BarWidget.qml` `glyphFor`/`labelFor` and popup order (`[2, 0, 1]`) consistent.
- Popup persistence status/action: use read-only `systemctl` checks (`/usr/bin/systemctl is-enabled/is-active --quiet` for both the main service and watch path unit, plus `is-failed --quiet` for the save service) and `FileView` for `/var/lib/asus-fan-mode-persist/mode`; no polling timers (refresh status when the popup opens and once at startup); never call `sudo` from QML. Healthy `On` shows no saved-mode detail: only a mismatch/failed save/inactive service surfaces `Needs attention`. The actions launch the installer or uninstaller in a visible terminal via `omarchy-launch-floating-terminal-with-presentation` with the plugin dir as cwd and a shell-quoted path; clicking either button must not close the popup.
- `previewMode` property in `BarWidget.qml` (`-1` live, `0/1/2` forced) drives the `look` previews and suppresses OSD/glass side effects. Preserve it when editing visual states. `preview/` is generated output and gitignored.
- `Osd.qml` is a custom `OverlayWindow` panel summoned from `BarWidget.qml` via `root.bar.shell.summon(moduleName, JSON payload)`; `omarchy-osd` is only the fallback. `osd-glass.sh` creates the matching Hyprland blur toggle once, serialized with `flock -n` and published with `mktemp`+`mv`, and calls `omarchy-restart-hyprctl` only in the creator.
- Bar widgets instantiate one per monitor: `BarWidget.qml` uses `root.bar.moduleWidgets` to let only the first peer run the OSD and glass sync.
- Fan changes arrive through `WatchedFile` (`sysfs_notify` → inotify); keep it event-driven and do not add polling timers.
- Inside `onModeChanged`, call `labelFor(root.mode)`/`glyphFor(root.mode)` directly; the bound `label`/`glyph` still hold the previous mode. The first valid read and `previewMode` only sync glass (no OSD), and an open popup suppresses the OSD.
- UI strings live in both `i18n/en.json` and `i18n/ru.json`; update both with the same keys.
- Styling uses Omarchy theme tokens (`Style`, `Commons.Color`, `Border.surfaceSpec`), not hardcoded colors/sizes.
- `.editorconfig`: 2-space indent, LF, final newline; Makefile tabs. Bump `manifest.json` version and add a `CHANGELOG.md` entry for user-visible releases.
