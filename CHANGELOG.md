# Changelog

All notable changes to this plugin are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## 1.3.2 - 2026-12-23

### Changed

- Shortened the persistence action labels to `Enable persistence…` /
  `Включить сохранение…` and `Uninstall persistence…` /
  `Удалить сохранение…` so they fit without auto-shrinking.
- Gave `Unknown` its own read-only **Check again** / **Проверить снова**
  action that re-runs the persistence status checks and reloads the saved state
  file; the installer command hint is now limited to `Off` and
  `Needs attention`.
- Made **Uninstall persistence…** a small muted right-aligned text link below
  the primary action instead of a second full-width button; healthy `On` shows
  only that link.

### Fixed

- The footer status row now measures its title and status with `TextMetrics`
  and stacks the status left-aligned under the title when both do not fit,
  removing the Russian `Needs attention` / `Unknown` overlap.

## 1.3.1 - 2026-12-23

### Changed

- Renamed the Balanced mode label to Normal (`Обычный`) to match the kernel's
  `normal` value, including its i18n key and preview filename.
- Shortened the bar tooltip to `<mode> · Fn + F5` in both languages.
- Renamed the popup heading to `ASUS Fan Boost Mode`
  (`Режим ASUS Fan Boost`) and moved the `Fn + F5` shortcut from the subtitle
  into a boxed hint beside the heading.

### Fixed

- Cycling the fan mode while the popup is open no longer briefly flashes
  `Needs attention` before the path-triggered save unit and state file catch up;
  a saved-mode mismatch is held during a 2-second settle window after a mode
  change and is reported only if it still exists when the window ends.

## 1.3.0 - 2026-12-22

### Added

- Event-driven `systemd.path` watcher and `asus-fan-mode-persist-save.service`
  that save the active fan mode immediately whenever it changes, with the
  existing shutdown save retained as a final fallback.
- Installer now upgrades an existing persistence installation in place by
  installing/enabling the watch path unit, saving the current mode before
  restarting both persistent units, and leaving matching state untouched.

### Changed

- The persistence helper verifies that the mode did not change while saving,
  retries until the saved value is stable, skips rewriting an already matching
  state file, and returns non-zero on save/restore failures.
- The popup no longer shows the saved mode while persistence is healthy. It
  shows `Needs attention` with a failure detail only for an inactive service,
  failed save, or current mode that does not match saved state.
- Persistence status checks now cover both the main service and the watch path
  unit; uninstall removes the save service and watch path while preserving
  state unless `--purge` is passed.

## 1.2.0 - 2026-12-22

### Added

- One-click **Uninstall boot persistence…** action in the popup footer when
  persistence is enabled (including while it needs attention), opening
  `./scripts/uninstall-persist.sh` in a visible terminal while preserving saved
  state.

## 1.1.0 - 2026-12-20

### Added

- Optional root-installed systemd persistence companion to save the active fan
  mode at clean shutdown and restore it at boot.
- Popup footer showing whether boot persistence is enabled and which mode is
  saved, with a one-click enable/repair action that opens a terminal.
- Documentation for installing/removing the persistence companion and the
  read-only plugin boundary.

### Changed

- Renamed the mode label from Turbo to Overboost to match the kernel naming.

## 1.0.1 - 2026-12-20

### Fixed

- Unknown `fan_boost_mode` values now hide the widget instead of being shown
  as a mode.
- The glass toggle is created only after a valid fan mode is read, so machines
  without the attribute no longer get a Hyprland toggle or reload.
- Toggle creation is locked and atomic, preventing concurrent starts from
  double-reloading Hyprland or leaving a truncated toggle file.

## 1.0.0 - 2026-12-14

### Added

- Initial bar widget showing the ASUS notebook fan profile from
  `/sys/devices/platform/asus-nb-wmi/fan_boost_mode`.
- Live glyph and label that follow Fn+F5, with the bar label hidden by default
  and `showLabel` available to show it.
- Popup listing all three fan modes.
- Vertical OSD with a large icon above the label and a glassy, theme-bordered
  card with Hyprland layer blur.
- English and Russian localization.
- Settings schema for `showLabel`.
