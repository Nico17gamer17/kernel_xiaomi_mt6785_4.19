#!/system/bin/sh
# Antes de que arranque Android: oculta el lector de huellas roto.
# El ajuste de la pantalla lo pone KernelSU con system.prop.

MODDIR=${0%/*}
F=/vendor/etc/permissions/android.hardware.fingerprint.xml

[ -f "$MODDIR/lector_muerto" ] && [ -f $F ] || exit 0
chmod 0644 "$MODDIR/sin_huella.xml"
chcon u:object_r:vendor_configs_file:s0 "$MODDIR/sin_huella.xml" &&
	mount -o bind "$MODDIR/sin_huella.xml" $F
