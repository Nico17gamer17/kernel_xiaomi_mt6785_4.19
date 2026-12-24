#!/system/bin/sh
# El arreglo de la pantalla se pone siempre. El de la huella, solo si el lector
# no responde: con un lector que funciona, quitarlo seria perderlo.

[ "$(getprop ro.board.platform)" = mt6785 ] || abort "! Este modulo es para el Redmi Note 8 Pro (begonia)"

ANTES=/data/adb/modules/lunaris_fix
n=$(logcat -d -t 20000 2>/dev/null | grep -c "Fingerprint HAL not available")
if [ "$n" -ge 100 ] || [ -f $ANTES/lector_muerto ]; then
	touch "$MODPATH/lector_muerto"
	ui_print "- El lector de huellas no responde y Android lo"
	ui_print "  llama sin parar: se apaga su servicio."
else
	ui_print "- El lector de huellas no da problemas: no se toca."
fi
ui_print "- La pantalla esperara a que la GPU termine cada imagen."
ui_print "- Reinicia para activarlo."
