# waybar-llcw

A [waybar](https://github.com/Alexays/Waybar) custom module + [fuzzel](https://codeberg.org/dnkl/fuzzel) dropdown for controlling [LL-Connect-Wireless](https://github.com/hwnprsd/LL-Connect-Wireless) — the Linux daemon for Lian Li wireless V1 fans.

Bar shows live PWM / temperature. Click for a top-right dropdown of presets (Silent / Balanced / Performance / Max / Quiet const), restart-daemon, edit-config, etc. Right-click restarts the daemon. Middle-click opens the daemon's live monitor in a terminal.

## Status

Tested on EndeavourOS + sway + waybar + fuzzel. Should work on any Wayland compositor that runs waybar and fuzzel.

## Requirements

- [`ll-connect-wireless`](https://github.com/hwnprsd/LL-Connect-Wireless) — the daemon (Arch AUR / build script in that repo)
- `waybar`, `fuzzel`, `jq`, `curl`
- *Optional*: `libnotify` (for `notify-send`), `foot` (for the middle-click monitor terminal — swap to your preferred terminal in the script)

## Install

```bash
git clone https://github.com/hwnprsd/waybar-llcw ~/src/waybar-llcw
cd ~/src/waybar-llcw
./install.sh
```

The installer copies the scripts and the fuzzel theme into `~/.config/`. The two snippets under `waybar/` you paste into your existing waybar config yourself — `install.sh` doesn't touch your config because the right module placement (and colour styling) is personal.

After pasting the snippets, reload waybar:

```bash
pkill -SIGUSR2 waybar
```

## What you get

**In the bar** — `󰈐 25%` with class names (`silent`, `balanced`, `performance`, `max`, `quiet`, `warning`, `stopped`, `custom`) you can colour via CSS. Tooltip lists per-fan PWM/RPM and the active spec. Falls back to the systemd journal for last-known PWM when the dongle is unplugged.

**Click** — fuzzel dropdown anchored top-right:

```
✓ Silent          curve  30:5,60:15,75:60,85:100
  Balanced        curve  30:15,55:30,75:60,85:100
  Performance    curve  30:40,55:60,75:85,85:100
  Max             linear 100%
  Quiet const    linear 25%
  Reload settings from config
  Restart daemon  systemctl restart
  Edit config…    $EDITOR
  Show /status    live JSON
  Close           Esc
```

**Right-click** — `ll-connect-wireless restart`.

**Middle-click** — `footclient -T llcw_monitor -e ll-connect-wireless monitor` (the daemon's built-in TUI).

## Customising presets

Edit the `SILENT_CURVE` / `BALANCED_CURVE` / `PERFORMANCE_CURVE` constants at the top of `scripts/llcw-control.sh` and the matching arrays at the top of `scripts/llcw-status.sh`. Curve format is the same as the daemon's CLI:

- `T:P,T:P,T:P,T:P` for curve mode (4 temperature/PWM points)
- Single integer for constant linear PWM, or `T:P,T:P` for a linear ramp

## How it talks to the daemon

- Reads `~/.config/ll-connect-wireless/config.json` for the active mode and curve.
- `GET /status` over the daemon's Unix socket at `/run/user/$UID/ll-connect-wireless/ll-connect-wireless.sock` for live temps / per-fan PWM and RPM.
- Applies changes via the `ll-connect-wireless settings ...` CLI (which writes config and signals the daemon).
- `POST /reload-settings` for explicit reloads.

## Known rough edges

- The fuzzel dropdown right-column alignment uses tab stops with a proportional font, so columns are close-to-aligned, not pixel-perfect.
- Tooltip text wrapping is at waybar's mercy; longer fan lists can wrap unflatteringly.

## Credits

- [hwnprsd/LL-Connect-Wireless](https://github.com/hwnprsd/LL-Connect-Wireless) — the daemon this controls (no-whiz fork of Yoinky3000/LL-Connect-Wireless).
- [Yoinky3000/LL-Connect-Wireless](https://github.com/Yoinky3000/LL-Connect-Wireless) — upstream daemon.
- [ealcantara22/OpenUniLink](https://github.com/ealcantara22/OpenUniLink) — original protocol reverse-engineering.

## License

MIT — see [LICENSE](LICENSE).
