#!/bin/bash
set -euo pipefail

root=$(realpath -- "$(dirname -- "${BASH_SOURCE[0]}")")
config=${XDG_CONFIG_HOME:-$HOME/.config}
state=${XDG_STATE_HOME:-$HOME/.local/state}/omarchy-pomodoro
bin=$HOME/.local/bin/omarchy-pomodoro
program=$HOME/.local/share/omarchy-pomodoro/omarchy-pomodoro
plugin=sumoward.pomodoro

python3 "$root/integration.py" uninstall auto "$config" "$bin"
if [[ -f $state/state ]]; then "$root/omarchy-pomodoro" discard; fi
if [[ -L $bin && $(readlink -- "$bin") == "$program" ]]; then
  rm -f -- "$bin" "$program"
  rmdir -- "${program%/*}" 2>/dev/null || true
fi
if [[ -f $state/waybar-signal ]]; then
  rm -f -- "$state/waybar-signal"
  if command -v omarchy-restart-waybar >/dev/null; then
    omarchy-restart-waybar
  fi
fi
if command -v hyprctl >/dev/null; then
  hyprctl reload >/dev/null || printf 'Reload Hyprland to remove Pomodoro shortcuts.\n' >&2
fi
if [[ -e $HOME/.config/omarchy/plugins/$plugin ]]; then
  omarchy plugin remove "$plugin" --yes
fi
printf 'Removed Pomodoro integration. Your timer configuration was kept.\n'
