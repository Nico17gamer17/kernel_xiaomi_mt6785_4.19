#!/system/bin/sh
# Aplica el refresco guardado ANTES de que arranque la interfaz (kernel con
# parches 0031-0034). Seguridad: si el arranque anterior no se confirmó,
# borra el valor y deja 60 Hz.
NODE=/sys/kernel/display_oc/refresh_rate
CONF=/data/adb/display_oc.conf
FLAG=/data/adb/display_oc.pending
LOG=/data/adb/display_oc.log
[ -f "$CONF" ] && [ -w "$NODE" ] || exit 0
if [ -f "$FLAG" ]; then rm -f "$FLAG" "$CONF"; exit 0; fi
touch "$FLAG"
FPS=$(cat $CONF)
echo "$FPS" > $NODE

# Tiempos de SurfaceFlinger: el ROM fija debug.sf.hwc.min.duration=17 ms,
# pensado para 60 Hz (16,7 ms por fotograma). A más Hz eso es más largo que
# un fotograma y SurfaceFlinger empieza a componer demasiado pronto (más
# latencia y peor ritmo). Se escala al refresco nuevo. Para no tocarlo,
# crea /data/adb/display_oc.nosftune
if [ "$FPS" -gt 60 ] 2>/dev/null && [ ! -f /data/adb/display_oc.nosftune ] \
   && command -v resetprop >/dev/null 2>&1; then
  HWC=$(getprop debug.sf.hwc.min.duration)
  case "$HWC" in
    ''|*[!0-9]*) ;;
    *) resetprop debug.sf.hwc.min.duration $((HWC * 60 / FPS)) ;;
  esac
fi

# Opcional: temporizador de vsync del compositor de MediaTek al mismo ritmo.
# Se activa creando /data/adb/display_oc.swvsync
if [ -f /data/adb/display_oc.swvsync ]; then
  if command -v resetprop >/dev/null 2>&1; then
    resetprop vendor.debug.sf.sw_vsync_fps "$FPS"
  else
    setprop vendor.debug.sf.sw_vsync_fps "$FPS"
  fi
fi

# Diagnóstico: guarda lo que el kernel respondió al compositor al arrancar
# (el dmesg se sobrescribe en pocos segundos).
setsid sh -c "sleep 6; dmesg | grep -iE 'display_oc|supported_fps|set_vsync|support arr|sw vsync' > $LOG; getprop vendor.debug.sf.sw_vsync_fps >> $LOG; echo hwc.min.duration=$(getprop debug.sf.hwc.min.duration) >> $LOG" </dev/null >/dev/null 2>&1 &
