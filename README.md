# Pomodoro for Omarchy

[![Check](https://github.com/sumoward/omarchy-pomodoro/actions/workflows/check.yml/badge.svg)](https://github.com/sumoward/omarchy-pomodoro/actions/workflows/check.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-1f7a4c.svg)](LICENSE)
[![Omarchy](https://img.shields.io/badge/Omarchy-3.x%20Waybar%20%7C%20Quattro-2b6777.svg)](https://omarchy.org)

A focus and break countdown for the Omarchy top bar. Works with both the Waybar desktop (Omarchy 3.x) and the native Quickshell plugin API (Quattro). The timer keeps running when the bar is hidden or restarted.

![Pomodoro for Omarchy top bar pill and phase overview](docs/images/pomodoro-preview.svg)

## Dependencies

- **Desktop:** Omarchy Quattro with the native plugin manager, or Omarchy 3.x with Waybar.
- **Timer:** Bash, a running systemd user session (`systemd-run` and `systemctl`), Linux utilities including `flock`, and `notify-send` (or Quattro's `omarchy-notification-send`) for desktop notifications.
- **Full installation and removal:** Git to get the checkout and Python 3 to edit desktop configuration. The marketplace's widget-only install does not require Python.
- **Optional sound:** `canberra-gtk-play`.

## Install

From a terminal in your Omarchy desktop session:

```sh
git clone https://github.com/sumoward/omarchy-pomodoro.git
cd omarchy-pomodoro
./install.sh
```

No sudo is needed. The installer detects your desktop, installs the CLI under `~/.local/bin`, and adds shortcuts to your user Hyprland bindings. On Waybar it adds a module on the right; on Quattro it installs and enables the native widget using Omarchy's plugin manager. Keep the checkout for updates and uninstall. If detection is ambiguous, use `./install.sh waybar` or `./install.sh native`.

If you only want the widget on Quattro, Omarchy can install it directly, without the CLI symlink or shortcuts:

```sh
omarchy plugin add https://github.com/sumoward/omarchy-pomodoro.git --enable
```

## Try it

| Action | Mouse | Shortcut |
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

- **Waybar:** Pull updates in the checkout and run `./install.sh` again. Run it again if an Omarchy Waybar refresh replaces your module. Quattro retires Waybar configuration, so run the installer again after upgrading to Quattro.
- **Quattro:** Pull updates in the checkout (if you used the installer), then run `omarchy plugin update sumoward.pomodoro`. Rerun the installer to update the standalone CLI. If you used the direct plugin command, only the plugin update is needed.
- **Full uninstall:** Run `./uninstall.sh` from the checkout. It removes the widget, CLI and marked config entries, cancels the running timer, and keeps your timer settings.
- **Marketplace or widget-only uninstall:** Right-click the widget to reset and cancel any running timer, then run:

  ```sh
  omarchy plugin remove sumoward.pomodoro
  ```

### Custom Waybar layouts

If the installer can't safely edit your config, use `./install.sh cli`, then put `"custom/pomodoro"` in your bar's preferred `modules-*` array and add this module to the same bar object:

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

Run `omarchy restart waybar`. Manual entries should be removed manually before uninstalling the CLI.

## Development

Run `make check` (ShellCheck, jq, Python 3, Bash tests, and optional Qt 6 QML syntax checking via `qmlformat`). To test real upstream config templates as well, set `OMARCHY_REFERENCE` to an Omarchy git checkout with `origin/master` and `origin/dev` fetched.

## License

MIT — see [LICENSE](LICENSE).
