#!/system/bin/sh
# Confirma el arranque: si el sistema llega a arrancar y aguanta 60 s,
# el valor se mantiene para el siguiente arranque.
until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 2; done
sleep 60
rm -f /data/adb/display_oc.pending
