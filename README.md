# Pomodoro for Omarchy

[![Check](https://github.com/sumoward/omarchy-pomodoro/actions/workflows/check.yml/badge.svg)](https://github.com/sumoward/omarchy-pomodoro/actions/workflows/check.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-1f7a4c.svg)](LICENSE)
[![Omarchy](https://img.shields.io/badge/Omarchy-3.x%20Waybar%20%7C%20Quattro-2b6777.svg)](https://omarchy.org)

A focus and break countdown for the Omarchy top bar. Works with both the Waybar desktop (Omarchy 3.x) and the native Quickshell plugin API (Quattro). The timer keeps running when the bar is hidden or restarted.

![Pomodoro for Omarchy top bar pill and phase overview](docs/images/pomodoro-preview.svg)

## Dependencies

- **Desktop:** Omarchy Quattro with the native plugin manager, or Omarchy 3.x with Waybar.
- **Timer:** Bash, a running systemd user session (`systemd-run` and `systemctl`), Linux utilities including `flock`, and `notify-send` (or Quattro's `omarchy-notification-send`) for desktop notifications.
- **CLI install:** Git to get the checkout. The marketplace's widget-only install does not require Git or `./install.sh`.
- **Optional sound:** `canberra-gtk-play`.

## Install

From a terminal in your Omarchy desktop session:

```sh
git clone https://github.com/sumoward/omarchy-pomodoro.git
cd omarchy-pomodoro
./install.sh
```

No sudo is needed. The installer detects your desktop and installs the CLI under `~/.local/bin`. On Quattro (`native`) it also installs and enables the native widget using Omarchy's plugin manager. Keep the checkout for updates and uninstall. If detection is ambiguous, use `./install.sh native`, `./install.sh waybar`, or `./install.sh cli`.

`./install.sh` never edits your `~/.config/waybar` or `~/.config/hypr` files. Add the Waybar module and optional Hyprland shortcuts manually using the snippets in [Manual desktop integration](#manual-desktop-integration).

If you only want the widget on Quattro, Omarchy can install it directly, without the CLI symlink:

```sh
omarchy plugin add https://github.com/sumoward/omarchy-pomodoro.git --enable
```

## Try it

| Action | Mouse | Optional shortcut |
| --- | --- | --- |
| Start, pause, or resume | Left click | Super + Ctrl + Shift + P |
| Reset the cycle | Right click | Super + Ctrl + Shift + Alt + P |
| Skip the current phase | Middle click | — |

Focus lasts 25 minutes, short breaks 5 minutes, and a 15-minute break follows every fourth completed focus session. When a phase ends, a desktop notification tells you what's next. The next phase waits for you to start it. Skipped focus sessions don't count toward the long break.

In a terminal, run `omarchy-pomodoro status` for the current phase or `omarchy-pomodoro --help` for all commands. For a quick notification test, set `work_minutes=1` as below, then reset and start the timer.

## Configure

Create `~/.config/omarchy-pomodoro/config` (or use `$XDG_CONFIG_HOME`). Set only the values you want to change:

```ini
work_minutes=25
short_minutes=5
long_minutes=15
sessions_per_long_break=4
sound=off
```

Use whole numbers from 1 to 1440. Changes to durations apply to the next timer you start. Set `sound=on` to also play a sound if `canberra-gtk-play` is installed. Pomodoro uses transient systemd user timers and respects the desktop notification settings. It sends notifications via `notify-send` or Quattro's notification command while the desktop session is available. If the user timer is lost, the next status read reconciles an elapsed phase.

## Update or uninstall

- **Waybar:** Pull updates in the checkout and run `./install.sh waybar` again to update the CLI.
- **Quattro:** Pull updates in the checkout (if you used the installer), then run `omarchy plugin update sumoward.pomodoro`. Rerun `./install.sh` to update the standalone CLI. If you used the direct plugin command, only the plugin update is needed.
- **Full uninstall:** Run `./uninstall.sh` from the checkout. It removes the Quattro widget (if installed) and the CLI, cancels any running timer, and keeps your timer settings. Remove any Waybar or Hyprland entries you added manually, then restart Waybar or reload Hyprland.
- **Marketplace or widget-only uninstall:** Right-click the widget to reset and cancel any running timer, then run:

  ```sh
  omarchy plugin remove sumoward.pomodoro
  ```

## Manual desktop integration

### Waybar (Omarchy 3.x)

Add `"custom/pomodoro"` to your preferred `modules-*` array in `~/.config/waybar/config.jsonc` and add this module to the same bar object:

```json
"custom/pomodoro": {
  "exec": "~/.local/bin/omarchy-pomodoro status --json",
  "return-type": "json",
  "interval": 1,
  "on-click": "~/.local/bin/omarchy-pomodoro toggle",
  "on-click-right": "~/.local/bin/omarchy-pomodoro reset",
  "on-click-middle": "~/.local/bin/omarchy-pomodoro skip"
}
```

Optionally add styling to `~/.config/waybar/style.css`:

```css
#custom-pomodoro {
  color: @foreground;
  padding: 0 8px;
}
#custom-pomodoro.paused { opacity: 0.6; }
#custom-pomodoro.short.running, #custom-pomodoro.long.running { font-style: italic; }
```

Then run `omarchy restart waybar`.

### Hyprland shortcuts (optional)

For Omarchy Quattro (`~/.config/hypr/bindings.lua`):

```lua
o.bind("SUPER + CTRL + SHIFT + P", "Toggle Pomodoro", "~/.local/bin/omarchy-pomodoro toggle")
o.bind("SUPER + CTRL + SHIFT + ALT + P", "Reset Pomodoro", "~/.local/bin/omarchy-pomodoro reset")
```

For Omarchy 3.x (`~/.config/hypr/bindings.conf`):

```ini
bindd = SUPER CTRL SHIFT, P, Toggle Pomodoro, exec, ~/.local/bin/omarchy-pomodoro toggle
bindd = SUPER CTRL SHIFT ALT, P, Reset Pomodoro, exec, ~/.local/bin/omarchy-pomodoro reset
```

Then run `hyprctl reload`.

## Development

Run `make check` (ShellCheck, jq, Python 3, Bash tests, and optional Qt 6 QML syntax checking via `qmlformat`).

## License

MIT — see [LICENSE](LICENSE).

## Documentation

- **[GitHub Wiki](https://github.com/sumoward/omarchy-pomodoro/wiki)** — Setup guide, architecture overview, usage FAQ, and AI lessons learned
- **[Contributing](CONTRIBUTING.md)** — How to report issues and submit changes
- **[Security Policy](SECURITY.md)** — How to report a vulnerability
- **[Code of Conduct](CODE_OF_CONDUCT.md)** — Community standards for contributors

## Styling

Financial Times look and feel: salmon paper (`#fff1e5`), dark ink (`#33302e`), claret (`#990f3d`) and teal (`#0d7680`) accents, clean rules and serif display headings. Status colours for warnings/errors are retained. Preview images may need recapture on Omarchy to reflect the current styling.
