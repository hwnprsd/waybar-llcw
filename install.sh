#!/bin/bash
# Idempotent installer for the waybar-llcw applet.
# Copies scripts and the fuzzel theme into ~/.config. Prints the JSON / CSS
# snippets you need to paste into your existing waybar config yourself.

set -euo pipefail

ROOT=$(cd -- "$(dirname -- "$0")" && pwd)
WAYBAR_DIR="$HOME/.config/waybar"
FUZZEL_DIR="$HOME/.config/fuzzel"

mkdir -p "$WAYBAR_DIR/scripts" "$FUZZEL_DIR"

install -m 0755 "$ROOT/scripts/llcw-status.sh"  "$WAYBAR_DIR/scripts/llcw-status.sh"
install -m 0755 "$ROOT/scripts/llcw-control.sh" "$WAYBAR_DIR/scripts/llcw-control.sh"
install -m 0644 "$ROOT/fuzzel/llcw.ini"         "$FUZZEL_DIR/llcw.ini"

cat <<'EOF'

✓ Scripts installed:
    ~/.config/waybar/scripts/llcw-status.sh
    ~/.config/waybar/scripts/llcw-control.sh
✓ Fuzzel theme installed:
    ~/.config/fuzzel/llcw.ini

Next steps (manual, because we can't safely edit your waybar config):

  1. Add the JSON snippet from waybar/config.snippet.jsonc into
     ~/.config/waybar/config (module definition + slot it into modules-right).
  2. Add the CSS rules from waybar/style.css.snippet to
     ~/.config/waybar/style.css.
  3. Reload waybar:  pkill -SIGUSR2 waybar

Requires: fuzzel, jq, curl, ll-connect-wireless (hwnprsd/LL-Connect-Wireless),
optional: libnotify (for notify-send), foot/footclient (middle-click monitor).
EOF
