#!/system/bin/sh
# Begonia Tweaks: núcleo usado por service.sh, apply.sh y la WebUI.
#   tweaks.sh apply        aplica /data/adb/begonia_tweaks.conf
#   tweaks.sh set CLAVE V  aplica un valor ahora y lo guarda en el conf
#   tweaks.sh dump         valores actuales (clave=valor) para la WebUI
#   tweaks.sh reset        vacía el conf (fábrica tras reiniciar)
CONF=/data/adb/begonia_tweaks.conf
LOG=/data/adb/begonia_tweaks.log
OC_CONF=/data/adb/display_oc.conf
MODDIR=${0%/*}

BP=/sys/kernel/battery_protection
CS=/sys/kernel/cpu_saver
G=/sys/kernel/gpu
DC=/sys/kernel/display_color

# Orden de aplicación: el perfil de carga antes que los valores sueltos,
# los topes de GPU después de sus ajustes.
KEYS="kprofiles_mode
charge_profile charge_limit charge_resume charge_watt thermal_guard
temp_limit temp_resume bypass_mode
cpu_saver cpu_saver_little_max cpu_saver_big_max
gpu_kprofiles_link gpu_kprofiles_battery_max gpu_kprofiles_performance_min
gpu_touch_boost gpu_touch_boost_freq gpu_touch_boost_ms
gpu_max_clock gpu_min_clock
color_red color_green color_blue color_saturation color_hue
headphone_gain mic_gain"

node_for() {
  case "$1" in
    kprofiles_mode) echo /sys/kernel/kprofiles/kp_mode ;;
    charge_profile) echo $BP/charge_profile ;;
    charge_limit) echo $BP/charge_limit ;;
    charge_resume) echo $BP/charge_resume ;;
    charge_watt) echo $BP/charge_watt ;;
    thermal_guard) echo $BP/thermal_guard ;;
    temp_limit) echo $BP/temp_limit ;;
    temp_resume) echo $BP/temp_resume ;;
    bypass_mode) echo $BP/bypass_mode ;;
    cpu_saver) echo $CS/enabled ;;
    cpu_saver_little_max) echo $CS/little_max ;;
    cpu_saver_big_max) echo $CS/big_max ;;
    gpu_min_clock) echo $G/gpu_min_clock ;;
    gpu_max_clock) echo $G/gpu_max_clock ;;
    gpu_touch_boost) echo $G/touch_boost ;;
    gpu_touch_boost_freq) echo $G/touch_boost_freq ;;
    gpu_touch_boost_ms) echo $G/touch_boost_ms ;;
    gpu_kprofiles_link) echo $G/kprofiles_link ;;
    gpu_kprofiles_battery_max) echo $G/kprofiles_battery_max ;;
    gpu_kprofiles_performance_min) echo $G/kprofiles_performance_min ;;
    color_red) echo $DC/red ;;
    color_green) echo $DC/green ;;
    color_blue) echo $DC/blue ;;
    color_saturation) echo $DC/saturation ;;
    color_hue) echo $DC/hue ;;
    headphone_gain) echo /proc/perfmgr/headphone_gain ;;
    mic_gain) echo /proc/perfmgr/mic_gain ;;
    *) return 1 ;;
  esac
}

conf_get() {
  [ -f "$CONF" ] || return 0
  grep -E "^$1=" "$CONF" | tail -n 1 | cut -d= -f2- | tr -d ' \r\t'
}

conf_put() {
  [ -f "$CONF" ] || cp "$MODDIR/begonia_tweaks.conf" "$CONF"
  if grep -qE "^$1=" "$CONF"; then
    sed -i "s|^$1=.*|$1=$2|" "$CONF"
  else
    echo "$1=$2" >> "$CONF"
  fi
}

write_node() {
  node=$(node_for "$1") || { echo "FAIL $1: clave desconocida"; return 1; }
  if [ ! -e "$node" ]; then
    echo "SKIP $1: $node no existe (¿kernel sin ese parche?)"
    return 1
  fi
  if echo "$2" > "$node" 2>/dev/null; then
    echo "OK   $1=$2"
  else
    echo "FAIL $1=$2 (valor fuera de rango)"
    return 1
  fi
}

valid_value() {
  case "$1" in
    ''|*[!A-Za-z0-9-]*) return 1 ;;
  esac
  return 0
}

cmd_apply() {
  echo "$(date) apply" > "$LOG"
  for k in $KEYS; do
    v=$(conf_get "$k")
    [ -n "$v" ] && write_node "$k" "$v" >> "$LOG"
  done
  return 0
}

cmd_set() {
  k=$1; v=$2
  if ! valid_value "$v" && [ -n "$v" ]; then
    echo "FAIL $k: valor no válido"; return 1
  fi
  if [ "$k" = refresh_rate ]; then
    # Overclock de pantalla: lo aplica el módulo display_oc al arrancar.
    if [ -z "$v" ] || [ "$v" = 60 ]; then
      rm -f "$OC_CONF"
    else
      echo "$v" > "$OC_CONF"
    fi
    echo "OK   refresh_rate=${v:-60} (reinicia para aplicarlo)"
    return 0
  fi
  node_for "$k" >/dev/null || { echo "FAIL $k: clave desconocida"; return 1; }
  if [ -z "$v" ]; then
    conf_put "$k" ""
    echo "OK   $k ya no se aplica al arrancar"
    return 0
  fi
  write_node "$k" "$v" || return 1
  conf_put "$k" "$v"
  # Un perfil de carga sustituye a los ajustes de carga sueltos guardados.
  if [ "$k" = charge_profile ]; then
    for c in charge_limit charge_resume charge_watt thermal_guard \
             temp_limit temp_resume; do
      conf_put "$c" ""
    done
  fi
  return 0
}

cmd_dump() {
  for k in $KEYS; do
    node=$(node_for "$k")
    if [ -e "$node" ]; then
      v=$(head -n 1 "$node" 2>/dev/null)
      [ "$k" = charge_profile ] && \
        v=$(echo "$v" | sed -n 's/.*\[\([a-z]*\)\].*/\1/p')
      echo "$k=$v"
    else
      echo "$k=__none__"
    fi
    echo "saved_$k=$(conf_get "$k")"
  done
  echo "refresh_rate=$(cat /sys/kernel/display_oc/refresh_rate 2>/dev/null)"
  echo "refresh_saved=$(cat $OC_CONF 2>/dev/null)"
  echo "display_oc_module=$([ -d /data/adb/modules/display_oc ] && \
    [ ! -f /data/adb/modules/display_oc/disable ] && echo 1 || echo 0)"
  echo "vsync=$(dumpsys SurfaceFlinger 2>/dev/null | \
    sed -n 's/.*activeMode=.*vsyncRate=\([0-9.]*\).*/\1/p' | head -n 1)"
  echo "gpu_freq_table=$(cat $G/gpu_freq_table 2>/dev/null)"
  echo "gpu_clock=$(cat $G/gpu_clock 2>/dev/null)"
  echo "gpu_busy=$(cat $G/gpu_busy 2>/dev/null | tr -d ' %')"
  for p in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$p" ] || continue
    f=$(cat "$p/scaling_available_frequencies" 2>/dev/null)
    [ -n "$f" ] || f=$(awk '{print $1}' "$p/stats/time_in_state" \
      2>/dev/null | tr '\n' ' ')
    echo "cpufreq_${p##*/}=$f"
  done
  echo "bat_soc=$(cat /sys/kernel/battery_info/soc 2>/dev/null)"
  echo "bat_temp=$(cat /sys/kernel/battery_info/temp 2>/dev/null)"
  echo "bat_current=$(cat /sys/kernel/battery_info/current_ma 2>/dev/null)"
  echo "bat_voltage=$(cat /sys/kernel/battery_info/voltage_mv 2>/dev/null)"
  echo "bat_health=$(cat /sys/kernel/battery_info/health 2>/dev/null)"
  echo "bat_cycles=$(cat /sys/kernel/battery_info/cycle_count 2>/dev/null)"
  echo "bat_full=$(cat /sys/kernel/battery_info/capacity_full_mah 2>/dev/null)"
  echo "chg_status=$(cat $BP/status 2>/dev/null)"
}

case "$1" in
  apply) cmd_apply ;;
  set) cmd_set "$2" "$3" ;;
  dump) cmd_dump ;;
  reset)
    cp "$MODDIR/begonia_tweaks.conf" "$CONF"
    echo "OK   configuración vaciada: reinicia para volver a fábrica" ;;
  *) echo "uso: $0 apply|set CLAVE VALOR|dump|reset"; exit 1 ;;
esac
