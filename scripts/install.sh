#!/bin/bash
# Install or sync ASUS Notebook Fan Mode into the Omarchy plugin directory.
set -euo pipefail

plugin_id="io.github.andreizhvaleuski.asus-notebook-fan-mode"
src="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
dest="$config_home/omarchy/plugins/$plugin_id"

runtime_files=(
  manifest.json
  BarWidget.qml
  Osd.qml
  osd-glass.sh
  i18n/en.json
  i18n/ru.json
)

for file in "${runtime_files[@]}"; do
  if [[ ! -f $src/$file ]]; then
    echo "error: missing runtime file: $src/$file" >&2
    exit 1
  fi
done

dest_real="$(realpath -m -- "$dest")"

if [[ $src == "$dest_real" ]]; then
  # Installed with `omarchy plugin add`: the repository already lives in the
  # plugin directory, so copying would only overwrite the files with themselves.
  echo "Repository is already the live plugin directory, skipping copy."
else
  mkdir -p "$dest/i18n"
  install -m 0644 "$src/manifest.json" "$dest/manifest.json"
  install -m 0644 "$src/BarWidget.qml" "$dest/BarWidget.qml"
  install -m 0644 "$src/Osd.qml" "$dest/Osd.qml"
  install -m 0755 "$src/osd-glass.sh" "$dest/osd-glass.sh"
  install -m 0644 "$src/i18n/en.json" "$dest/i18n/en.json"
  install -m 0644 "$src/i18n/ru.json" "$dest/i18n/ru.json"
fi

omarchy plugin validate "$dest"

# A failed rescan must not fail the install: the files are already in place and
# the shell picks them up on its next reload.
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || \
  echo "note: could not rescan the shell; reload it later to load the plugin." >&2

echo "Installed ASUS Notebook Fan Mode ($plugin_id) into $dest"
