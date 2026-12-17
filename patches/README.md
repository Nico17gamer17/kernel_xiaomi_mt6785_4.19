# Parches para begonia 4.19

El CI (`.github/workflows/build.yml`) aplica todos los `*.patch` de esta
carpeta con `git am` sobre `lineage-23.2`, añade KernelSU-Next
(`v3.4.0-legacy`, hook por syscall table + hooks manuales de 0006) y
compila `Image.gz-dtb` + módulos.

| Parche | Qué hace |
|---|---|
| 0001-0003 | Kprofiles v6.0.0, rate limits de schedutil por modo, modo auto por framebuffer |
| 0004 | Carga: fixes de POX + control de carga en `/sys/kernel/battery_protection` (manteniendo límites de fábrica) |
| 0005-0006 | Compatibilidad KernelSU-Next: `path_umount()`, `probe_kernel_write()` y hooks manuales |
| 0007 | WLAN gen4m: los códigos internos de beacon timeout de MediaTek ya no llegan a cfg80211 (POX 6809e1c30) |
| 0008 | Display: recuperación automática del OVL cuando una capa deja de completarse (POX c80eeecd2) |
| 0009 | Scheduler: BORE en CFS (POX 29d95a258), ajustable en `/proc/sys/kernel/sched_bore*` / `sched_burst_*` |
| 0010 | MCDI: inicializar el hrtimer antes de asignar el callback (POX 29d95a258) |
| 0011 | `vm.page-cluster=0`, `vm.watermark_scale_factor=200`, TCP Fast Open cliente+servidor (POX) |
| 0012 | GPU (GED): margen DVFS dinámico en modo rendimiento (POX 7312ba2cc) |
| 0013 | `CONFIG_SULTAN_DEBLOAT` (filtro de printk de POX, corregido). Desactivado por defecto |
| 0014 | Config: F2FS con compresión, Btrfs, NTFS, ISO9660, UDF, crypto ARMv8 CE (GHASH/CRC32), BBR por defecto |
| 0015 | `md_patcher` de [pox-imei-fixer](https://github.com/POX-project/pox-imei-fixer) como módulo (`CONFIG_POX_MD_PATCHER=m`) |

## pox-imei-fixer

Cada build genera `md_patcher-<uname -r>.ko` compilado contra ese mismo
kernel (vermagic y CRCs de `MODVERSIONS` exactos). Está en el artefacto
`md_patcher-<versión>` y dentro del zip, en la carpeta
`pox-imei-fixer/` (AnyKernel3 no la flashea).

Para usarlo, copia el `.ko` a `data/begonia/` de pox-imei-fixer antes de
generar el paquete (`./mtk_imei.sh`). Su `pick_module.sh` lo elige por
coincidencia exacta con `uname -r`.

Úsalo solo para restaurar el IMEI original de tu propio teléfono (el de
la etiqueta o la caja) y guarda el backup de particiones de módem que
genera la herramienta.

## Mejoras de POX que no se portaron

- Carga ilimitada/forzar 18 W y quitar los fallbacks de 500 mA: se
  mantienen los límites de fábrica, igual que en 0004.
- Auto-arranque al conectar el cargador (anula el modo de carga con el
  teléfono apagado).
- Hardening que exige `CAP_SYS_ADMIN` en los nodos de política térmica y
  de batería: los daemons de vendor que no son root dejarían de poder
  escribirlos.
- APUSYS (no se compila en mt6785), `gaming_mode` / `/proc/perfmgr`
  (el árbol ya usa Kprofiles), audio mt6359, perfiles de color y
  backlight: dependen de interfaces de 4.14 o de la app de POX.
