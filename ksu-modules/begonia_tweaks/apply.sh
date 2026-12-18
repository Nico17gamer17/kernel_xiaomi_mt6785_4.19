#!/system/bin/sh
# Aplica /data/adb/begonia_tweaks.conf. Se puede ejecutar a mano.
CONF=/data/adb/begonia_tweaks.conf
LOG=/data/adb/begonia_tweaks.log
[ -f "$CONF" ] || exit 0
echo "$(date) apply" > "$LOG"

set_node() {
  val=$(grep -E "^$1=" "$CONF" | tail -n 1 | cut -d= -f2- | tr -d ' \r\t')
  [ -n "$val" ] || return 0
  if [ ! -e "$2" ]; then
    echo "SKIP $1: $2 no existe (¿kernel sin ese parche?)" >> "$LOG"
    return 0
  fi
  if echo "$val" > "$2" 2>/dev/null; then
    echo "OK   $1=$val" >> "$LOG"
  else
    echo "FAIL $1=$val (valor fuera de rango)" >> "$LOG"
  fi
}

BP=/sys/kernel/battery_protection
CS=/sys/kernel/cpu_saver
G=/sys/kernel/gpu
DC=/sys/kernel/display_color

set_node kprofiles_mode /sys/kernel/kprofiles/kp_mode

set_node charge_profile $BP/charge_profile
set_node charge_limit $BP/charge_limit
set_node charge_resume $BP/charge_resume
set_node charge_watt $BP/charge_watt
set_node thermal_guard $BP/thermal_guard
set_node temp_limit $BP/temp_limit
set_node temp_resume $BP/temp_resume

set_node cpu_saver $CS/enabled
set_node cpu_saver_little_max $CS/little_max
set_node cpu_saver_big_max $CS/big_max

set_node gpu_kprofiles_link $G/kprofiles_link
set_node gpu_kprofiles_battery_max $G/kprofiles_battery_max
set_node gpu_kprofiles_performance_min $G/kprofiles_performance_min
set_node gpu_touch_boost $G/touch_boost
set_node gpu_touch_boost_freq $G/touch_boost_freq
set_node gpu_touch_boost_ms $G/touch_boost_ms
set_node gpu_max_clock $G/gpu_max_clock
set_node gpu_min_clock $G/gpu_min_clock

set_node color_red $DC/red
set_node color_green $DC/green
set_node color_blue $DC/blue
set_node color_saturation $DC/saturation
set_node color_hue $DC/hue

set_node headphone_gain /proc/perfmgr/headphone_gain
set_node mic_gain /proc/perfmgr/mic_gain
exit 0
