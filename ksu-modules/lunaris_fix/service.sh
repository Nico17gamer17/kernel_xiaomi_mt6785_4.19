#!/system/bin/sh
# Con Android ya arrancado, escribe en la lista de modulos lo que hay de verdad.

MODDIR=${0%/*}
until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 3; done
sleep 20

case $(getprop debug.sf.latch_unsignaled) in
0) p="pantalla: espera a la GPU" ;;
*) p="pantalla: SIN CAMBIAR" ;;
esac
n=$(logcat -d -t 3000 2>/dev/null | grep -c "Fingerprint HAL not available")
if [ "$n" -ge 10 ]; then h="huella: SIGUE llamando al lector sin parar"
elif [ -f "$MODDIR/lector_muerto" ]; then h="huella: servicio apagado"
else h="huella: sin tocar"; fi
sed -i "s|^description=.*|description=$p. $h.|" "$MODDIR/module.prop"
