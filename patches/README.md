# Parches para begonia 4.19

El CI (`.github/workflows/build.yml`) aplica todos los `*.patch` de esta
carpeta con `git am` sobre `lineage-23.2`, añade KernelSU-Next
(`v3.4.0-legacy`, hook por syscall table + hooks manuales de 0006) y
compila `Image.gz-dtb` + módulos.

| Parche | Qué hace |
|---|---|
| 0001-0003 | Kprofiles v6.0.0, rate limits de schedutil por modo, modo auto por framebuffer |
| 0004 | Carga: fixes de POX + control de carga en `/sys/kernel/battery_protection` (manteniendo límites de fábrica) |
| 0005-0006 | Compatibilidad KernelSU-Next: `path_umount()`, `probe_kernel_write()` y hooks manuales (reboot, execve, vfs_read, input) |
| 0007 | WLAN gen4m: los códigos internos de beacon timeout de MediaTek ya no llegan a cfg80211 (POX 6809e1c30) |
| 0008 | Display: recuperación automática del OVL cuando una capa deja de completarse (POX c80eeecd2) |
| 0009 | Scheduler: BORE en CFS (POX 29d95a258), ajustable en `/proc/sys/kernel/sched_bore*` / `sched_burst_*` |
| 0010 | MCDI: inicializar el hrtimer antes de asignar el callback (POX 29d95a258) |
| 0011 | `vm.page-cluster=0`, `vm.watermark_scale_factor=200`, TCP Fast Open cliente+servidor (POX) |
| 0012 | GPU (GED): margen DVFS dinámico en modo rendimiento (POX 7312ba2cc) |
| 0013 | `CONFIG_SULTAN_DEBLOAT` (filtro de printk de POX, corregido). Desactivado por defecto |
| 0014 | Config: F2FS con compresión, Btrfs, NTFS, ISO9660, UDF, crypto ARMv8 CE (GHASH/CRC32), BBR por defecto |
| 0015 | `md_patcher` de [pox-imei-fixer](https://github.com/POX-project/pox-imei-fixer) como módulo (`CONFIG_POX_MD_PATCHER=m`) |
| 0016 | KernelSU-Next: hooks su-compat manuales en `faccessat`/`statx`/`execve` (el hook por tabla de syscalls no surte efecto en este kernel, las apps con permiso no veían `/system/bin/su`) |
| 0017 | GPU: sube el techo de la Mali-G76 de begonia (G90T) de 806 a 850 MHz (desbloquea un OPP ya caracterizado, 0.800 V). Lo extiende 0018 |
| 0018 | GPU: selector de frecuencia estilo Kprofiles en `/proc/gpufreq/gpufreq_level` → `0`=806 MHz, `1`=850 MHz (por defecto), `2`=900 MHz. Abre el segmento hasta el OPP 0 y aplica el tope elegido en `mt_gpufreq_target()`; PTPOD intacto (sigue fijándose al OPP ≤0.800 V) |
| 0019 | GPU: expone el uso de memoria en `/proc/mali/gpu_memory` (total + por proceso en páginas/KB/MB). El nodo `gpu_memory` de Mali vivía bajo `CONFIG_DEBUG_FS` (desactivado); este va bajo `CONFIG_PROC_FS`. No toca el `memory_usage` existente |

## Control de GPU (`/proc/gpufreq/gpufreq_level`)

Selector tipo Kprofiles para el techo de la GPU:

```
echo 0 > /proc/gpufreq/gpufreq_level   # 806 MHz  (stock, menos consumo)
echo 1 > /proc/gpufreq/gpufreq_level   # 850 MHz  (por defecto)
echo 2 > /proc/gpufreq/gpufreq_level   # 900 MHz  (rendimiento)
cat   /proc/gpufreq/gpufreq_level      # nivel actual + techo en KHz
```

El tope solo limita el máximo; el gobernador (GED) sigue bajando la
frecuencia cuando no hace falta, así que el nivel 2 no fuerza 900 MHz
constantes. El boost por interacción (tocar la pantalla, abrir apps) ya
lo gestiona la PowerHAL de Android vía `perfmgr`/`fpsgo` y el boost de
GPU del GED; subir aquí el techo es lo que les deja llegar más alto.

## Reparación de IMEI (pox-imei-fixer y mtk_imei)

Cada build genera `md_patcher-<uname -r>.ko` compilado contra ese mismo
kernel (vermagic y CRCs de `MODVERSIONS` exactos). Está en el artefacto
`md_patcher-<versión>` y dentro del zip, en la carpeta
`pox-imei-fixer/` (AnyKernel3 no la flashea).

El mismo `.ko` sirve para las dos herramientas; es un módulo, así que
hay que usar el compilado contra este kernel exacto (vermagic y CRCs de
`MODVERSIONS`), no uno prebuilt de otra versión.

- **[pox-imei-fixer](https://github.com/POX-project/pox-imei-fixer)**:
  copia el `.ko` a `data/begonia/` y genera el paquete (`./mtk_imei.sh`).
  Su `pick_module.sh` lo elige por coincidencia exacta con `uname -r`.
- **[timjosten/mtk_imei](https://github.com/timjosten/mtk_imei)** (el
  original): copia el `.ko` a `data/begonia/` como
  `md_patcher-<versión>.ko` y pon esa misma `<versión>` (el `uname -r`,
  p. ej. `4.19.325-cip137-st21-PoWeR+`) en el campo `kernel` de
  `config.txt`, con `patch_cert` en 1. El tool lo mete en el zip como
  `vendor/lib/modules/md_patcher.ko` y lo carga por su `md_patcher.rc`.
  Los `.ko` que trae para begonia son de 4.14, no cargan en este kernel.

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
