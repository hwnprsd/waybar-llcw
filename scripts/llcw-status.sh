#!/bin/bash
# Waybar custom module: live state of ll-connect-wireless fan daemon.
# Emits one JSON object per invocation; waybar polls on its interval.

set -u

SOCK="/run/user/$(id -u)/ll-connect-wireless/ll-connect-wireless.sock"
CONFIG="$HOME/.config/ll-connect-wireless/config.json"
UNIT="ll-connect-wireless.service"

# Preset fingerprints — must stay in sync with llcw-control.sh.
declare -A CURVE_PRESETS=(
    ["30:5,60:15,75:60,85:100"]="Silent"
    ["30:15,55:30,75:60,85:100"]="Balanced"
    ["30:40,55:60,75:85,85:100"]="Performance"
)
declare -A LINEAR_PRESETS=(
    ["25/25/60/61"]="Quiet"
    ["100/100/60/61"]="Max"
)

emit() {
    local text=$1 tooltip=$2 class=$3
    jq -cn --arg t "$text" --arg tt "$tooltip" --arg c "$class" \
        '{text:$t,tooltip:$tt,class:$c,alt:$c}'
}

# Daemon status (cheaper than /status, never 500s).
if ! systemctl --user is-active --quiet "$UNIT"; then
    emit "󰈐 off" "ll-connect-wireless.service is not running.\nLeft-click to start." "stopped"
    exit 0
fi

# Pull state from config — always available, even when dongle is unplugged.
if ! cfg=$(cat "$CONFIG" 2>/dev/null); then
    emit "󰈐 ?" "Config not readable:\n$CONFIG" "warning"
    exit 0
fi

mode=$(jq -r '.mode // "?"' <<<"$cfg")
cpu_curve=$(jq -r '.CPU_FAN_CURVE // ""' <<<"$cfg")
lin=$(jq -r '"\(.linear.min_pwm)/\(.linear.max_pwm)/\(.linear.min_temp)/\(.linear.max_temp)"' <<<"$cfg")

case "$mode" in
    curve)  preset=${CURVE_PRESETS[$cpu_curve]:-Custom}; spec="$cpu_curve" ;;
    linear) preset=${LINEAR_PRESETS[$lin]:-Custom};      spec="$lin" ;;
    *)      preset="?"; spec="" ;;
esac

# Try /status — works when dongle is connected.
status_json=$(curl -s --max-time 1 --unix-socket "$SOCK" -w '\n%{http_code}' http://localhost/status 2>/dev/null)
http_code=$(tail -n1 <<<"$status_json")
body=$(sed '$d' <<<"$status_json")

if [[ "$http_code" == "200" ]]; then
    cpu_temp=$(jq -r '.cpu_temp // empty' <<<"$body")
    fan_count=$(jq -r '.fans | length' <<<"$body")
    avg_pwm=$(jq -r '[.fans[] | select(.rx_type != 255) | .pwm] | if length > 0 then (add/length|round) else 0 end' <<<"$body")
    fan_lines=$(jq -r '.fans[] | select(.rx_type != 255) | "  fan \(.channel): PWM \(.pwm)%, RPM \([.rpm[]|tostring]|join("/"))"' <<<"$body")
    class=$([[ "$preset" == "Custom" ]] && echo "custom" || echo "${preset,,}")
    temp_disp=$(printf "%.0f" "${cpu_temp:-0}")
    text="󰈐 ${avg_pwm}%"
    tooltip="Mode: $mode · $preset
CPU: ${cpu_temp}°C  →  PWM ${avg_pwm}%
Bound fans: $fan_count
$fan_lines

Spec: $spec
Left-click: menu · Right-click: restart daemon"
    emit "$text" "$tooltip" "$class"
    exit 0
fi

# Dongle disconnected — /status 500s. Fall back to journal for current PWM/temp.
last=$(journalctl --user -u "$UNIT" -n 60 --no-pager -o cat 2>/dev/null | grep -E '\[temp\] .* changed .* -> [0-9]+ \(temp=' | tail -n1)
if [[ -n "$last" ]]; then
    pwm=$(grep -oE '\-> [0-9]+' <<<"$last" | grep -oE '[0-9]+')
    temp=$(grep -oE 'temp=[0-9.]+' <<<"$last" | cut -d= -f2)
    text="󰈐 ${pwm}% ⚠"
    tooltip="Dongle not detected (USB disconnect).
Daemon running, last computed:
  Mode: $mode · $preset
  CPU: ${temp}°C  →  PWM ${pwm}%

Left-click: menu · Right-click: restart daemon"
    emit "$text" "$tooltip" "warning"
else
    text="󰈐 ⚠"
    tooltip="Daemon up, no dongle and no recent activity.
Mode: $mode · $preset
Left-click: menu · Right-click: restart daemon"
    emit "$text" "$tooltip" "warning"
fi
