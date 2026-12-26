# Shown in the language of the phone. An existing configuration is kept.
case "$(getprop persist.sys.locale)" in
  es*) MADE="Creado" KEPT="Se conserva tu" OPEN="Abre el panel desde la pestaña Módulos de KernelSU" ;;
  *) MADE="Created" KEPT="Keeping your" OPEN="Open the panel from the Modules tab of KernelSU" ;;
esac
if [ ! -f /data/adb/begonia_tweaks.conf ]; then
  cp "$MODPATH/begonia_tweaks.conf" /data/adb/begonia_tweaks.conf
  ui_print "- $MADE /data/adb/begonia_tweaks.conf"
else
  ui_print "- $KEPT /data/adb/begonia_tweaks.conf"
fi
ui_print "- $OPEN"
set_perm "$MODPATH/apply.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/tweaks.sh" 0 0 0755
