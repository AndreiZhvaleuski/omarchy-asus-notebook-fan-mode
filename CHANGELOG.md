# Changelog

All notable changes to this plugin are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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
