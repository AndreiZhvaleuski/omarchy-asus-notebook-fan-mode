# AGENTS.md

Omarchy bar-widget/panel plugin (QML/Quickshell) that read-only displays the ASUS fan profile from `/sys/devices/platform/asus-nb-wmi/fan_boost_mode`.

## Commands

```bash
make -f scripts/Makefile validate   # omarchy plugin validate .
make -f scripts/Makefile install    # sync runtime files to ~/.config/omarchy/plugins/<id> and rescan shell
make -f scripts/Makefile look       # render preview/{turbo,balanced,silent}.png via `omarchy agent look plugin`
```

There is no test suite. Verify changes with `validate` and `look`.

## Non-obvious constraints

- Plugin id is `io.github.andreizhvaleuski.asus-notebook-fan-mode` (first-party `omarchy.*` ids are reserved). Keep it, the OSD layer namespace `io-github-andreizhvaleuski-asus-notebook-fan-mode-osd` (`Osd.qml` + `osd-glass.sh`), and the glass-toggle filename `io-github-andreizhvaleuski-asus-notebook-fan-mode-osd-glassy.lua` consistent across files.
- `scripts/install.sh` copies an explicit `runtime_files` list. Any new runtime file (QML, script, `i18n/*.json`) must also be added there and to the README install list.
- Never write `fan_boost_mode`; Fn+F5 is the only switch (read-only sysfs access).
- Mode mapping: `0` Balanced, `1` Turbo, `2` Silent, anything else/missing hides the widget. Keep `BarWidget.qml` `glyphFor`/`labelFor` and popup order (`[2, 0, 1]`) consistent.
- `previewMode` property in `BarWidget.qml` (`-1` live, `0/1/2` forced) drives the `look` previews and suppresses OSD/glass side effects. Preserve it when editing visual states. `preview/` is generated output and gitignored.
- `Osd.qml` is a custom `OverlayWindow` panel summoned from `BarWidget.qml` via `root.bar.shell.summon(moduleName, JSON payload)`; `omarchy-osd` is only the fallback. `osd-glass.sh` creates the matching Hyprland blur toggle once, serialized with `flock -n` and published with `mktemp`+`mv`, and calls `omarchy-restart-hyprctl` only in the creator.
- Bar widgets instantiate one per monitor: `BarWidget.qml` uses `root.bar.moduleWidgets` to let only the first peer run the OSD and glass sync.
- Fan changes arrive through `WatchedFile` (`sysfs_notify` → inotify); keep it event-driven and do not add polling timers.
- Inside `onModeChanged`, call `labelFor(root.mode)`/`glyphFor(root.mode)` directly; the bound `label`/`glyph` still hold the previous mode. The first valid read and `previewMode` only sync glass (no OSD), and an open popup suppresses the OSD.
- UI strings live in both `i18n/en.json` and `i18n/ru.json`; update both with the same keys.
- Styling uses Omarchy theme tokens (`Style`, `Commons.Color`, `Border.surfaceSpec`), not hardcoded colors/sizes.
- `.editorconfig`: 2-space indent, LF, final newline; Makefile tabs. Bump `manifest.json` version and add a `CHANGELOG.md` entry for user-visible releases.
