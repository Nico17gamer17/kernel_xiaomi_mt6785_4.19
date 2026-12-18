# Instalación: copia la configuración de ejemplo si aún no tienes una.
if [ ! -f /data/adb/begonia_tweaks.conf ]; then
  cp "$MODPATH/begonia_tweaks.conf" /data/adb/begonia_tweaks.conf
  ui_print "- Creado /data/adb/begonia_tweaks.conf"
else
  ui_print "- Se conserva tu /data/adb/begonia_tweaks.conf"
fi
set_perm "$MODPATH/apply.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/tweaks.sh" 0 0 0755
