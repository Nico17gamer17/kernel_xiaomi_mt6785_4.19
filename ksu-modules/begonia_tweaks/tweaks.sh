#!/system/bin/sh
# Begonia Tweaks: núcleo usado por service.sh, apply.sh y la WebUI.
#   tweaks.sh apply        aplica /data/adb/begonia_tweaks.conf
#   tweaks.sh set CLAVE V  aplica un valor ahora y lo guarda en el conf
#   tweaks.sh dump         valores actuales (clave=valor) para la WebUI
#   tweaks.sh stats        solo lo que cambia solo (la WebUI lo pide cada 3 s)
#   tweaks.sh reset        vacía el conf (fábrica tras reiniciar)
# La WebUI solo mira si la respuesta empieza por OK, FAIL o SKIP.
CONF=/data/adb/begonia_tweaks.conf
LOG=/data/adb/begonia_tweaks.log
OC_CONF=/data/adb/display_oc.conf
MODDIR=${0%/*}

BP=/sys/kernel/battery_protection
CS=/sys/kernel/cpu_saver
G=/sys/kernel/gpu
DC=/sys/kernel/display_color
PM=/proc/perfmgr
CF=/sys/devices/system/cpu/cpufreq
WB=/sys/kernel/wakelock_blocker

# Orden de aplicación: el perfil de carga antes que los valores sueltos, los
# topes de GPU después de sus ajustes y el governor antes que los suyos.
KEYS="kprofiles_mode
cpu_governor cpu_freq_margin cpu_iowait_boost sched_bore
charge_profile charge_limit charge_resume charge_watt fast_charge
thermal_guard temp_limit temp_resume bypass_mode
wakelock_list wakelock_blocker
gpu_level
cpu_saver cpu_saver_little_max cpu_saver_big_max
gpu_kprofiles_link gpu_kprofiles_battery_max gpu_kprofiles_performance_min
gpu_touch_boost gpu_touch_boost_freq gpu_touch_boost_ms
gpu_max_clock gpu_min_clock
color_mode color_red color_green color_blue color_saturation color_hue
touch_sensitivity dt2w vibrator_strength
headphone_gain mic_gain
tcp_congestion swappiness io_scheduler"

# Archivo (o archivos) del kernel de cada ajuste
node_for() {
  case "$1" in
    cpu_governor) echo $CF/policy*/scaling_governor ;;
    cpu_freq_margin) echo $CF/policy*/schedutil/freq_margin ;;
    cpu_iowait_boost) echo $CF/policy*/schedutil/iowait_boost_enable ;;
    sched_bore) echo /proc/sys/kernel/sched_bore ;;
    fast_charge) echo $PM/fast_charge ;;
    wakelock_list) echo $WB/list ;;
    wakelock_blocker) echo $WB/enabled ;;
    gpu_level) echo /proc/gpufreq/gpufreq_level ;;
    color_mode) echo $PM/color_mode ;;
    touch_sensitivity) echo $PM/touch_sensitivity ;;
    dt2w) echo $PM/dt2w ;;
    vibrator_strength) echo $PM/vibrator_strength ;;
    tcp_congestion) echo /proc/sys/net/ipv4/tcp_congestion_control ;;
    swappiness) echo /proc/sys/vm/swappiness ;;
    io_scheduler) echo /sys/block/sd*/queue/scheduler ;;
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
    headphone_gain) echo $PM/headphone_gain ;;
    mic_gain) echo $PM/mic_gain ;;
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
  nodes=$(node_for "$1") || { echo "FAIL $1: clave desconocida"; return 1; }
  for node in $nodes; do
    if [ ! -e "$node" ]; then
      echo "SKIP $1: $node no existe (¿kernel sin ese parche?)"
      return 1
    fi
    if ! echo "$2" > "$node" 2>/dev/null; then
      echo "FAIL $1=$2 (valor fuera de rango)"
      return 1
    fi
  done
  echo "OK   $1=$2"
}

# Los nombres de wakelocks llevan más signos que el resto de valores
valid_value() {
  case "$1" in
    wakelock_list) case "$2" in *[!A-Za-z0-9_.:\;-]*) return 1 ;; esac ;;
    *) case "$2" in *[!A-Za-z0-9-]*) return 1 ;; esac ;;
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
  if ! valid_value "$k" "$v"; then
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
    [ "$k" = wakelock_list ] && write_node "$k" "" >/dev/null
    conf_put "$k" ""
    echo "OK   $k ya no se aplica al arrancar"
    return 0
  fi
  write_node "$k" "$v" || return 1
  conf_put "$k" "$v"
  # Un perfil de carga sustituye a los ajustes de carga sueltos guardados.
  if [ "$k" = charge_profile ]; then
    for c in charge_limit charge_resume charge_watt fast_charge \
             thermal_guard temp_limit temp_resume; do
      conf_put "$c" ""
    done
  fi
  # schedutil empieza con sus valores de fábrica cada vez que se elige
  if [ "$k" = cpu_governor ] && [ "$v" = schedutil ]; then
    for c in cpu_freq_margin cpu_iowait_boost; do
      v=$(conf_get "$c")
      [ -n "$v" ] && write_node "$c" "$v" >/dev/null
    done
  fi
  return 0
}

# clave=primera línea del archivo, sin lanzar ningún proceso
show() {
  v=
  [ -r "$2" ] && read -r v < "$2" 2>/dev/null
  echo "$1=$v"
}

cmd_dump() {
  for k in $KEYS; do
    set -- $(node_for "$k")
    if [ -e "$1" ]; then
      v=
      # sh lee de byte en byte y los números de /proc/sys solo dan el primero
      case "$1" in
        /proc/sys/*) v=$(cat "$1" 2>/dev/null) ;;
        *) read -r v < "$1" 2>/dev/null ;;
      esac
      # Estos no devuelven el valor a secas
      case "$k" in
        charge_profile|io_scheduler) v=${v#*\[}; v=${v%%\]*} ;;
        gpu_level) v=${v#level: }; v=${v%% *} ;;
        color_mode) v=${v#color_mode: } ;;
      esac
      echo "$k=$v"
    else
      echo "$k=__none__"
    fi
    echo "saved_$k=$(conf_get "$k")"
  done
  show cpu_governors $CF/policy0/scaling_available_governors
  show tcp_available /proc/sys/net/ipv4/tcp_available_congestion_control
  show io_schedulers /sys/block/sda/queue/scheduler
  show vibrator_max /sys/class/leds/vibrator/vmax_max
  [ -e $PM/torch_brightness ] && show torch $PM/torch_brightness
  echo "refresh_rate=$(cat /sys/kernel/display_oc/refresh_rate 2>/dev/null)"
  echo "refresh_saved=$(cat $OC_CONF 2>/dev/null)"
  echo "display_oc_module=$([ -d /data/adb/modules/display_oc ] && \
    [ ! -f /data/adb/modules/display_oc/disable ] && echo 1 || echo 0)"
  echo "vsync=$(dumpsys SurfaceFlinger 2>/dev/null | \
    sed -n 's/.*activeMode=.*vsyncRate=\([0-9.]*\).*/\1/p' | head -n 1)"
  echo "gpu_freq_table=$(cat $G/gpu_freq_table 2>/dev/null)"
  for p in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$p" ] || continue
    f=$(cat "$p/scaling_available_frequencies" 2>/dev/null)
    [ -n "$f" ] || f=$(awk '{print $1}' "$p/stats/time_in_state" \
      2>/dev/null | tr '\n' ' ')
    echo "cpufreq_${p##*/}=$f"
  done
  echo "module_version=$(sed -n 's/^version=//p' "$MODDIR/module.prop")"
  echo "kernel=$(uname -r)"
}

cmd_stats() {
  I=/sys/kernel/battery_info
  show bat_soc $I/soc
  show bat_temp $I/temp
  show bat_current $I/current_ma
  show bat_voltage $I/voltage_mv
  show bat_health $I/health
  show bat_cycles $I/cycle_count
  show bat_full $I/capacity_full_mah
  show chg_status $BP/status
  show kprofiles_mode /sys/kernel/kprofiles/kp_mode
  show cpu_cur0 $CF/policy0/scaling_cur_freq
  show cpu_cur6 $CF/policy6/scaling_cur_freq
  show gpu_clock $G/gpu_clock
  show gpu_busy $G/gpu_busy
  show uptime /proc/uptime
  for z in /sys/class/thermal/thermal_zone*; do
    t=
    read -r t < "$z/type" 2>/dev/null
    [ "$t" = mtktscpu ] && show cpu_temp "$z/temp" && break
  done
  echo "--mon"
  cat /sys/kernel/battery_monitor/status 2>/dev/null
  echo "--cpu"
  grep '^cpu' /proc/stat
  echo "--mem"
  grep -E '^(MemTotal|MemAvailable|SwapTotal|SwapFree):' /proc/meminfo
}

case "$1" in
  apply) cmd_apply ;;
  set) cmd_set "$2" "$3" ;;
  dump) cmd_dump ;;
  stats) cmd_stats ;;
  reset)
    cp "$MODDIR/begonia_tweaks.conf" "$CONF" && rm -f "$OC_CONF" || exit 1
    echo "OK   configuración vaciada: reinicia para volver a fábrica" ;;
  *) echo "uso: $0 apply|set CLAVE VALOR|dump|stats|reset"; exit 1 ;;
esac
