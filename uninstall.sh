#!/bin/bash
set -euo pipefail

root=$(realpath -- "$(dirname -- "${BASH_SOURCE[0]}")")
state=${XDG_STATE_HOME:-$HOME/.local/state}/omarchy-pomodoro
bin=$HOME/.local/bin/omarchy-pomodoro
program=$HOME/.local/share/omarchy-pomodoro/omarchy-pomodoro
plugin=sumoward.pomodoro

if [[ -f $state/state ]]; then "$root/omarchy-pomodoro" discard; fi
if [[ -L $bin && $(readlink -- "$bin") == "$program" ]]; then
  rm -f -- "$bin" "$program"
  rmdir -- "${program%/*}" 2>/dev/null || true
fi
rm -f -- "$state/waybar-signal"
if [[ -e $HOME/.config/omarchy/plugins/$plugin ]]; then
  omarchy plugin remove "$plugin" --yes
fi
printf 'Removed Pomodoro. Your timer configuration was kept; remove any manually added Waybar or Hyprland entries.\n'
