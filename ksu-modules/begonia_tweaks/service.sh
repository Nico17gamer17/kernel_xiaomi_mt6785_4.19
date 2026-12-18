#!/system/bin/sh
# Espera a que Android termine de arrancar y aplica los ajustes.
MODDIR=${0%/*}
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 2; done
sleep 5
sh "$MODDIR/tweaks.sh" apply
