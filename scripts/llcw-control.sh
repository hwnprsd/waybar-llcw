#!/bin/bash
# Waybar custom module action: wofi menu to control ll-connect-wireless presets.
# Selecting an entry applies it via the llcw CLI and refreshes the bar module.

set -u

SOCK="/run/user/$(id -u)/ll-connect-wireless/ll-connect-wireless.sock"
CONFIG="$HOME/.config/ll-connect-wireless/config.json"
LLCW=/usr/bin/ll-connect-wireless
NOTIFY=$(command -v notify-send || echo true)
WAYBAR_SIGNAL=8   # matches "signal": 8 in waybar config for custom/llcw

# Preset fingerprints — must stay in sync with llcw-status.sh.
SILENT_CURVE="30:5,60:15,75:60,85:100"
BALANCED_CURVE="30:15,55:30,75:60,85:100"
PERFORMANCE_CURVE="30:40,55:60,75:85,85:100"

# Detect current preset to mark it in the menu.
cfg=$(cat "$CONFIG" 2>/dev/null || echo '{}')
mode=$(jq -r '.mode // "?"' <<<"$cfg")
cpu_curve=$(jq -r '.CPU_FAN_CURVE // ""' <<<"$cfg")
lin_min=$(jq -r '.linear.min_pwm // 0' <<<"$cfg")
lin_max=$(jq -r '.linear.max_pwm // 0' <<<"$cfg")

mark() { [[ $1 == "$2" ]] && printf '✓ ' || printf '  '; }

current=""
case "$mode" in
    curve)
        case "$cpu_curve" in
            "$SILENT_CURVE")      current=Silent ;;
            "$BALANCED_CURVE")    current=Balanced ;;
            "$PERFORMANCE_CURVE") current=Performance ;;
            *)                    current=Custom ;;
        esac ;;
    linear)
        if [[ $lin_min -eq 100 && $lin_max -eq 100 ]]; then current=Max
        elif [[ $lin_min -eq 25 && $lin_max -eq 25 ]];   then current=Quiet
        else current=Custom; fi ;;
esac

# macOS-style two-column rows: "<mark><name><TAB><right-col>".
# tabs=22 in llcw.ini aligns the right column.
row() { printf '%s%s\t%s\n' "$(mark "$1" "$current")" "$2" "$3"; }

menu=$(
    row Silent      "Silent"       "curve  $SILENT_CURVE"
    row Balanced    "Balanced"     "curve  $BALANCED_CURVE"
    row Performance "Performance"  "curve  $PERFORMANCE_CURVE"
    row Max         "Max"          "linear 100%"
    row Quiet       "Quiet const"  "linear 25%"
    row "" "Reload settings" "from config"
    row "" "Restart daemon"  "systemctl restart"
    row "" "Edit config…"    "\$EDITOR"
    row "" "Show /status"    "live JSON"
    row "" "Close"           "Esc"
)

# Drop down from under the bar (top-right). Uses the dedicated llcw.ini so
# this menu also closes when it loses focus (clicking elsewhere dismisses).
choice=$(printf '%s\n' "$menu" | fuzzel --dmenu --config "$HOME/.config/fuzzel/llcw.ini") || exit 0

apply_curve() { $LLCW settings set-mode curve >/dev/null && $LLCW settings curve set-cpu-curve "$1" >/dev/null; }
apply_linear() { $LLCW settings set-mode linear >/dev/null && $LLCW settings linear set-curve "$1" >/dev/null; }

case "$choice" in
    *Silent*)      apply_curve "$SILENT_CURVE"      && msg="Silent profile"      ;;
    *Balanced*)    apply_curve "$BALANCED_CURVE"    && msg="Balanced profile"    ;;
    *Performance*) apply_curve "$PERFORMANCE_CURVE" && msg="Performance profile" ;;
    *Max*)         apply_linear "100"               && msg="Max (100%)"          ;;
    *Quiet\ const*) apply_linear "25"               && msg="Quiet const (25%)"   ;;
    *Reload\ settings*)
        curl -s --max-time 2 --unix-socket "$SOCK" -X POST http://localhost/reload-settings >/dev/null && msg="Reloaded settings" ;;
    *Restart\ daemon*)
        $LLCW restart >/dev/null && msg="Daemon restarted" ;;
    *Edit\ config*)
        footclient -T "llcw config" -e "${EDITOR:-nano}" "$CONFIG" &
        msg="" ;;
    *Show\ /status*)
        body=$(curl -s --max-time 2 --unix-socket "$SOCK" http://localhost/status)
        $NOTIFY -t 8000 "ll-connect-wireless /status" "$(jq -C . <<<"$body" 2>/dev/null || echo "$body")"
        msg="" ;;
    *Close*) exit 0 ;;
    *) exit 0 ;;
esac

[[ -n "$msg" ]] && $NOTIFY -t 2500 "Lian Li fans" "$msg"
pkill -RTMIN+$WAYBAR_SIGNAL waybar 2>/dev/null || true
