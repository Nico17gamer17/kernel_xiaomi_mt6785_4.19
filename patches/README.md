# Parches para begonia 4.19 — RAMA EXPERIMENTAL

> ⚠️ **Esta es la rama `claude/pox-full-experimental`.** Añade sobre la
> serie estable (0001-0019) todo lo de POX que se dejó fuera por
> precaución: fixes de corriente de carga (0020), el hardening de
> interfaces (0021) y la capa `gaming_mode` de POX (0022). El safety timer
> queda **activo** (0023 revierte el `CONFIG_MTK_CHARGER_UNLIMITED` de
> 0020). Úsala solo en tu propio teléfono y vigila temperatura/batería. Si
> algo se porta mal, vuelve a la rama `claude/gifted-hamilton-l3joax`.

> ❗ **Gestor de root: la app oficial KernelSU v3.3.2.**
> `ksud` no carga ningún módulo si la app y el kernel no hablan el mismo
> protocolo (UAPI), y este kernel habla el número 7, el de
> [KernelSU v3.3.2](https://github.com/tiann/KernelSU/releases/tag/v3.3.2).
> La app KernelSU-Next ya no vale: desinstálala antes (los módulos se quedan),
> abre KernelSU una vez y reinicia, para que cambie el `ksud` de la app
> anterior. Los módulos que cambian archivos de `/system` necesitan un
> [metamódulo](https://kernelsu.org/es_ES/guide/metamodule.html), como
> `meta-overlayfs`.
>
> KernelSU, por sí mismo, necesita un kernel 5.10. Este lleva su adaptación a
> kernels más viejos: la rama `legacy` de KernelSU-Next (diciembre de 2026) con
> los parches de [`kernelsu/`](kernelsu).

El CI (`.github/workflows/build.yml`) aplica todos los `*.patch` de esta
carpeta con `git am` sobre `lineage-23.2`, añade KernelSU (rama `legacy` de
KernelSU-Next con los parches de `kernelsu/`, hooks manuales de 0006) y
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
| **0020** ⚠️ | **Corriente de carga** (POX `be3cc8ea2`+`4b0ee2aa3`): quita los fallbacks de 500 mA en dual-switch/switch charging (deja intactos META/ATM). El `CONFIG_MTK_CHARGER_UNLIMITED` que apagaba el safety timer lo **revierte 0023** |
| **0021** | **Hardening** (POX `db8f3c28a`): `CAP_SYS_ADMIN` en thermal `tp_pid`/`tp_test`, OTG test USB (+`compat_ioctl`, modo 0660), `tee_procfs` (arregla overflow de 1 byte + check de permiso) y los sysfs/ioctls de calibración de la batería. Solo rechaza escrituras no-root a interfaces de prueba |
| **0022** ⚠️ | **Capa `gaming_mode` de POX** (los nodos `/proc/perfmgr/*`): porta `gaming_mode.c` (4117 líneas) + el motor de color de POX a `ddp_color.c` + una capa de compatibilidad `gaming_mode_compat.c`. Crea ~30 nodos; **unos funcionan de verdad, otros solo guardan el valor** (ver tabla abajo) |
| **0023** | **Safety timer activo + `battery_bypass` real**: revierte `CONFIG_MTK_CHARGER_UNLIMITED` (los temporizadores de seguridad HW y SW vuelven a estar activos; se mantienen los fixes de corriente de 0020) y hace que `/proc/perfmgr/battery_bypass` use el mismo mecanismo real que `/sys/kernel/battery_protection/bypass_mode` (exporta `mtk_chg_ctl_bypass_set/get`): con `1` retiene la carga de la batería y el equipo corre desde VBUS |
| **0024** | **Más nodos `/proc/perfmgr` funcionales**: `battery_limit`, `charge_watt`, `battery_status`, `fast_charge` (control de carga real), `touch_game_mode`, `touch_sensitivity`, `dt2w` (touchfeature de Xiaomi del panel activo), `vibrator_strength`, `torch_brightness` y `wakelock_blocker` (nuevo, estilo Boeffla). Arregla además un leak de memoria en el cambio de modo de los drivers de touch NT36672A/FTS8719 |
| **0025** | **Compilador e I/O**: `-O3` (+ LTO a O3), código para Cortex-A55/A76 (`-mcpu=cortex-a55`, ARMv8.2-A), zram con `lz4` por defecto y *writeback throttling* (WBT) del bloque. Todo con opciones de Kconfig propias, desactivables |
| **0026** | **Info de batería** en `/sys/kernel/battery_info/`: ciclos, salud, capacidad real/de diseño, corriente, voltaje, temperatura y % (solo lectura, datos del fuel gauge) |
| **0027** | **Audio (MT6359)**: `headphone_gain` (+0-8 dB en auriculares) y `mic_gain` (+0-4 pasos de 6 dB en el micro) pasan a ser reales. Arregla además un off-by-one en el índice de ganancia del micro |
| **0028** | **schedutil afinable**: nuevos tunables `freq_margin`, `hispeed_load`/`hispeed_freq` e `iowait_boost_enable`. Por defecto se comporta igual que stock |
| **0029** | **Red + governor**: `fq_codel` como qdisc por defecto, CAKE y PIE disponibles, 8 algoritmos TCP más (bbr sigue por defecto) y el governor `conservative` |
| **0030** | **Carga inteligente**: `charge_resume` y `temp_resume` eligen en qué % / a qué temperatura vuelve a cargar tras parar por límite o por calor |
| **0031** ⚠️ | **Overclock de pantalla** opcional (60-70 Hz) en `/sys/kernel/display_oc/refresh_rate`. Nunca se guarda: cada arranque empieza en 60 Hz |
| **0032** ⚠️ | Overclock: informa a Android del refresco real (si se aplica antes de que arranque la interfaz, con el módulo `display_oc` v2 en `post-fs-data`) |
| **0033** ⚠️ | Overclock: informa también del refresco por `DISP_IOCTL_GET_VSYNC_FPS` (la otra vía por la que el compositor de MediaTek pregunta los Hz) |
| **0034** ⚠️ | Overclock: el compositor de MediaTek construye su modo de pantalla con `DISP_IOCTL_GET_SUPPORTED_FPS` (y cae a 60 Hz si falla, como pasaba siempre sin ARR). Con el overclock activo ahora devuelve el refresco real |
| **0035** ⚠️ | Overclock: rellena también `vsyncFPS` en `MTKFB_GET_DISPLAY_IF_INFORMATION` (stock lo deja a 0, que el compositor toma como 60 Hz) |
| **0036** ⚠️ | Overclock: **la clave**. El compositor de MediaTek solo lee sus modos de pantalla (`GET_MULTI_CONFIGS`) si el kernel anuncia `DISP_FEATURE_DYNFPS`; si no, usa 60 Hz. Con el overclock activo se anuncia y se responde con un único modo al refresco real |
| **0037** | GPU: interfaz estándar `/sys/kernel/gpu` (modelo, carga, reloj, tabla, mín/máx en MHz), enlace con Kprofiles (batería limita la GPU, rendimiento sube el mínimo) y boost al tocar la pantalla |
| **0038** | Batería: tope de CPU en modo batería de Kprofiles (`/sys/kernel/cpu_saver`); con la pantalla apagada se activa solo |
| **0039** | Batería: monitor de consumo `/sys/kernel/battery_monitor` (gasto con pantalla encendida/apagada, %/h, deep sleep) |
| **0040** | Carga: perfiles `charge_profile` (salud / normal / rápida) en `/sys/kernel/battery_protection` |
| **0041** | Pantalla: color tipo KCAL `/sys/kernel/display_color` (rojo/verde/azul, saturación, tono) sobre el corrector de color del hardware, compatible con la luz nocturna |
| **0042** | Arranque: no usar la cabecera de `log_store` si el cargador no la dejó (puntero nulo) |
| **0043** | UFS: no liberar el gestor de claves de cifrado con la primera cola de disco |
| **0044** | USB: `extcon-mtk-usb` deshace la conexión si tiene que repetir su inicio (memoria liberada) |
| **0045** | Memoria: `userfaultfd` apunta el grupo de cada página antes de publicarla. Lo usa el recolector de basura de Android todo el tiempo; descuadraba el recuento y podía escribir en una página ya liberada |
| **0046** | Planificador: al cambiar el refuerzo de una tarea en marcha, el procesador quedaba marcado como libre y la tarea siguiente borraba el refuerzo (`bucket->value > rq_clamp` en el registro) |
| **0047** | ROMs de 4.14: controlador `schedtune` sobre `uclamp`. Sin él `init` aborta y el teléfono vuelve a fastboot |
| **0048** | ROMs de 4.14: `swappiness` hasta 200 (piden 190) |
| **0049** | ROMs de 4.14: zram se activa solo como swap a los dos minutos si el sistema no lo ha hecho (`zram.autoswap=0` lo quita) |
| **0050** | ROMs de 4.14: USB con los nombres antiguos (`musb-hdrc`, `usb3_xhci`): adb, archivos y pendrives por OTG |
| **0051** | ROMs de 4.14: puerto Type-C también en `/sys/class/dual_role_usb` |
| **0052** | Infrarrojo: `/dev/irtx`, el que usa el servicio de estas ROMs |
| **0053** | ROMs de 4.14: nodos de refuerzo al tocar y al abrir aplicaciones (`/proc/perfmgr/boost_ctrl`, `cpufreq/mtk`) |
| **0054** | Android 16 y 17: `netbpfload` y `netd` ven la versión `5.10.249`; exigen 5.4 o 5.10 y, si no, el teléfono se reinicia (`bpfloader-failed`). El resto del sistema sigue viendo 4.19 |
| **0055** | Vídeo: acepta el `vpud` de los vendor de 4.14 (ports de HyperOS), que usa mensajes de 72 bytes; sin esto repetía la orden sin parar y el teléfono se congelaba |
| **0056** | Huella: cada orden a la TEE retenía el cerrojo de hotplug de todo el kernel; ahora usa uno propio. Avisa en el registro si la TEE no contesta en 10 s |
| **0057** | NFC: da corriente al chip seguro (pagos). El nodo de la eMMC, que begonia no tiene, se quedaba con su pin de encendido (GPIO168); la TEE esperaba al chip para siempre |
| **0058** | Android 17: `init` ya no lee `init.rc` hasta el final, sino los bytes que dice `fstat()`; las órdenes que KernelSU añade detrás no se veían y ningún módulo arrancaba |
| **[`kernelsu/`](kernelsu)** | Para KernelSU, no para el kernel. 0001: leer también los `.rc` de los módulos en `/metadata/vold`. 0002: no dormir con el cerrojo de la política SELinux tomado |

## ROMs hechas para el kernel 4.14 (parches 0047-0053)

LunarisAOSP y otras muchas ROMs de begonia traen un kernel 4.14 y usan
cosas que este no tenía. Con los parches 0047-0053 el kernel ofrece las
dos cosas a la vez, así que hay un solo zip. AxionOS, hecha para 4.19,
usa de todo esto el infrarrojo; lo demás no le estorba.

LunarisAOSP 3.14 arranca y funciona en un teléfono de verdad. En un
emulador, además, LunarisAOSP 3.14 y AxionOS 2.9 arrancan enteras (con
SELinux estricto) y funcionan: swap, modos USB, pendrive por OTG,
infrarrojo (hasta el PWM), refuerzo de CPU, batería y temperatura.

En LunarisAOSP 3.14 se ven a veces fallos de imagen. El kernel no registra
ningún corte de pantalla ni fallo de la GPU, y los controladores gráficos de
la ROM son los mismos que en AxionOS; lo que cambia es un ajuste,
`debug.sf.latch_unsignaled=1`, que enseña cada imagen sin esperar a que la
GPU la termine. El módulo [`lunaris_fix`](../ksu-modules/lunaris_fix) lo
desactiva; **falta confirmar que con eso desaparecen**. También apaga el
servicio de huella si el lector no responde: la ROM lo llama unas 200 veces
por segundo, sin parar.

Los archivos que cifró el kernel 4.14 de Lunaris se leen con este, y al
revés (probado en ext4 y f2fs), así que por esa parte no hace falta
formatear para cambiar de uno a otro. Eso se probó en el emulador, sin el
entorno seguro de verdad: haz copia de tus datos.

Si no arranca, restaura en TWRP la copia de Boot de tu ROM: el zip solo
cambia esa partición.

## HyperOS 4 (Android 17) y los parches 0054-0057

El cargador BPF de Android 16 no acepta un kernel anterior a 5.4, y el de
Android 17 uno anterior a 5.10. LunarisAOSP cambia esa comprobación en la
propia ROM; un port de HyperOS 4 no, y con este kernel se reiniciaba a los
17 segundos. Lo que esas versiones necesitan de verdad es el BPF de 5.10, que
este kernel ya tiene portado, así que el parche 0054 se lo dice a esos dos
programas y a nadie más: no es un 5.10, y en "Acerca del teléfono" sigue
saliendo 4.19.

Se comprobó en el emulador con el `netbpfload`, el `bpfloader` y la parte de
`netd` de la imagen oficial de Android 17: sin el parche se paran con el mismo
mensaje que el teléfono; con él se cargan todos los programas de red y los 14
enganches funcionan con tráfico real. Después, un teléfono con un port de
HyperOS 4 arrancó con este kernel.

Ese teléfono se congeló al poco. El vendor del port conserva el demonio de
vídeo (`vpud`) de Android 11, hecho para el kernel 4.14, y sus mensajes a
`/dev/vcu` tienen otro tamaño: el driver los rechazaba, dos hilos del demonio
repetían la orden sin pausa y cada rechazo escribía una línea (unas 4100 en los
últimos tres segundos del registro). No hubo pánico: se reinició con la tecla.
El parche 0055 reconoce ese demonio y traduce lo que cambia: tamaño, numeración
de los mensajes, configuración del codificador y niveles HEVC. Las medidas se
sacaron del `vpud` oficial de MIUI V12.5.3. S263 y XVID, que este driver no
tiene, irán por software. Con él, ese teléfono llegó a la pantalla de bloqueo.

Ahí se congeló otra vez. El registro se corta para Android a los 54 segundos,
justo cuando el servicio de huella enciende el reloj del sensor, y el kernel
sigue escribiendo mensajes de batería hasta los 107. En el volcado de una app
parada hay un hilo (por su posición, el JIT) bloqueado en `membarrier()`,
que necesita el cerrojo de hotplug (`cpu_hotplug_lock`). El driver de la TEE lo
tomaba como escritor en cada orden de huella. El parche 0056 le da un cerrojo
propio y deja el del kernel solo en lectura, y avisa en el registro de las
órdenes que la TEE no contesta.

Con él, el teléfono siguió dando problemas, pero el aviso señaló la orden: la
del servicio del chip seguro (`com.android.se`), justo después de que el driver
P61 lo "encendiera". La huella solo esperaba detrás, porque la TEE atiende una
orden cada vez. Con el kernel 4.14 esa orden tarda 50 ms.

El pin que enciende el NFC y su chip seguro es el GPIO168, que también puede
ser el DAT0 de una eMMC. El árbol de dispositivos tenía activado el nodo de la
eMMC. begonia usa UFS y el driver se retira, pero el kernel ya le había dado
los pines y nadie los devuelve. `gpio_set_value()` no cambia el modo del pin,
así que el chip seguía apagado. El parche 0057 desactiva ese nodo (la microSD es
otro) y cambia esas llamadas por `gpio_direction_output()`, que sí lo recupera.
**El parche 0057 compila, pero aún no se ha probado en un teléfono.**

Con el bootloader original de Xiaomi hace falta además que la imagen `boot`
lleve dentro una copia del `dtbo` del teléfono (el instalador la pone desde los
parches 0059-0064): ese bootloader rechaza un `dtbo` sin firmar de Xiaomi y le
da al kernel el árbol de dispositivos de 4.14. La partición `dtbo` solo se lee.

## One UI 9 port v24 (Android 17)

Arranca en un teléfono con este kernel. Antes se comparó, sin arrancarla, lo
que la ROM pide con lo que da su kernel (4.14.357-Ultima) y lo que da este:

- Particiones: erofs con LZ4 y apex en ext4. Este kernel los lee.
- BPF: su cargador prueba todos los programas de Samsung en cualquier versión
  (solo se salta los de 6.1 en adelante) y sigue si uno falla. Las funciones que
  usan están aquí, salvo dos o tres de kernels más nuevos que tampoco tiene pox.
- `cgroups.json` monta `schedtune`, que aquí existe sobre uclamp.
- iptables, controles de sonido y `dtbo`: nada que Ultima tenga y este no.
- Vídeo: su `libvpud_vcodec.so` es el mismo archivo con el que se hizo el 0055.
- `ioctl` de los binarios de vendor: solo faltan los de depuración (`mmprofile`)
  y `/proc/svp_region` (vídeo protegido de los códecs OMX de 32 bits).
- Nodos: faltan los de rendimiento de `fpsgo` y parte de `perfmgr`, igual que en
  HyperOS.

Lo que falló fueron los módulos de KernelSU: ninguno arrancaba. KernelSU añade sus órdenes al final de `init.rc` mientras `init` lo
lee. En la `libbase.so` de Android 17, `ReadFdToString()` pide `st_size` a
`fstat()` y para al llegar a esos bytes; antes leía hasta el final del archivo.
El parche 0058 suma esas órdenes al tamaño. Confirmado en un teléfono con esta
ROM, la app KernelSU v3.3.2 y el módulo `mtk_imei`. HyperOS 4 también es Android
17 y debería ir igual, pero ahí no se ha probado.

El instalador de esa ROM escribe además el preloader, `lk`, la TEE, el módem,
`dtbo`, `vbmeta` y el recovery.

Al empaquetar: el bootloader usa el árbol de dispositivos de la cabecera de
`boot`, que sale del archivo `dtb` del zip y no del que va pegado a la imagen. Hay
que cambiar los dos.

## Supreme Kernel (parches 0059-0067)

Desde aquí el kernel se llama **Supreme** (`4.19.325-cip137-st21-Supreme+`) y
hay un solo zip para AOSP y ports. Lo exclusivo de One UI va en la rama
`claude/supreme-oneui`. La versión de One UI está probada en un teléfono con
One UI 9; la general está **sin probar en un teléfono**.

- **0059, refuerzo al tocar.** El 4.14 mantiene un mínimo de CPU mientras se
  toca la pantalla. Este kernel solo tenía los avisos del servicio de energía,
  que sueltan a los 120 ms, así que abrir el panel de notificaciones iba casi
  entero sin refuerzo. Ahora: A55 a 1,5 GHz, A76 a 1,53 GHz y `uclamp` del 60 %
  para la app en pantalla, hasta 300 ms después del último toque. En el modo
  batería de Kprofiles no actúa. Se ajusta en
  `/sys/module/touch_boost/parameters/` (`enabled`, `little_khz`, `big_khz`,
  `uclamp_pct`, `hold_ms`).
- **0060, `process_madvise()`.** Es la llamada con la que Android comprime en
  zram la memoria de las apps en segundo plano. Sin ella fallaba siempre.
- **0061, reclamar memoria sin esperar bloqueos.** `kswapd` ya no espera a los
  bloqueos que la app en pantalla necesita para mapear memoria.
- **0062, `process_mrelease()`.** `lmkd` recupera al momento la memoria de la
  app que acaba de matar.
- **0063, `cgroup.kill`.** Android mata una app entera de una vez y no proceso a
  proceso.
- **0064, nombre.**
- **0065, hilos pesados a los núcleos grandes.** Medido en One UI 9: al abrir el
  panel, el hilo de la interfaz solo pasaba en los A76 el 24 % del tiempo que
  estaba activo. Un hilo que llenaba un A55 no salía de ahí, porque el reparto
  entre grupos de núcleos no se abre hasta que se llena el grupo entero; y con
  el sistema cargado se elegía el núcleo al revés (lo ligero a los grandes y lo
  pesado a los pequeños). El 4.14 no tenía ninguno de los dos problemas. Con el
  parche, en el mismo teléfono y la misma prueba: 72 % en los A76, tirones del
  16,4 % al 5,9 % y fotograma típico de 48 a 32 ms. Puede gastar algo más con
  carga alta: está por medir.
- **0066 y 0067, control por fotograma.** Las ROM hechas para MediaTek avisan al
  kernel, por `/proc/perfmgr/perf_ioctl`, de cada fotograma que entrega una app;
  aquí ese archivo no existía y los avisos se perdían. FPSGO, que los usa en el
  4.14, no se puede portar: lo que calcula cuánto cuesta un fotograma es un
  módulo cerrado para aquel kernel, y sin él el resto nunca sube nada. Este
  control es nuestro y más sencillo: mantiene un mínimo de CPU solo para los
  hilos que hacen los fotogramas de la app en pantalla, lo sube si no llegan a
  tiempo con la CPU ocupada (no si frena la GPU o el propio juego) y va al
  máximo mientras un fotograma atrasado sigue en marcha, 100 ms como mucho. Se
  quita solo a los 250 ms del último fotograma y nunca baja de lo que elegiría
  el sistema. En el modo batería de Kprofiles no actúa.
  - Apagar: `echo 0 > /sys/module/frame_boost/parameters/enabled`. También
    `headroom_pct` (20) y `rescue_pct` (100).
  - Ver qué hace: `cat /proc/perfmgr/frame_boost`.
  - En ROM que no mandan los avisos (lo normal en AOSP) no hace nada.
  - **Sin medir todavía en un teléfono**: solo se ha probado su lógica con
    tareas simuladas.

Para comprobar que Android los usa: `dumpsys activity | grep -i compact` (los
contadores suben al pasar apps al fondo) y `logcat -b all | grep "was reaped"`.

Se descartó por ahora **MGLRU** (la gestión de memoria del 6.1): el port a 4.19
que se encontró (crDroid, `sm8250`, rama `15.0-alioth`) no compila al activarlo,
porque `get_swappiness()` usa una variable que no existe. Son unas 2700 líneas
en la parte del kernel que decide qué memoria se tira, y un error ahí puede
estropear datos: no se incluye sin poder probarlo antes.

## Supreme-OneUI: solo en esta rama (parches 0901 y siguientes)

Esta rama (`claude/supreme-oneui`) es la general más lo que solo usa One UI. Para
AOSP y HyperOS es mejor la general. Probado en un teléfono con One UI 9: arranca
y los cuatro módulos de Freecess conectan (falta usarlo varios días).

**0901, *Freecess*.** Es el congelador de apps en segundo plano de Samsung. Al
arrancar, `system_server` pregunta al kernel por netlink (protocolo 31 en
MediaTek) y monta el congelador de cgroup v1 con el nombre `sfreezer`. Aquí no
respondía nadie y el montaje fallaba, así que One UI lo dejaba apagado. El
kernel avisa a One UI cuando una app congelada recibe una llamada binder, una
señal o un paquete TCP, para que la descongele a tiempo. Sale del 4.19 del
Galaxy A13 (SM-A137F), con comprobaciones de tamaño y permiso añadidas y sin
trabajo por paquete cuando no se vigila a nadie.

Para comprobarlo (root): `dmesg | grep freecess` tiene que enseñar cuatro líneas
`module N: port ...`, y `ls /dev/freezer` las carpetas `frozen`, `olaf` y
`abnormal`. Si alguna app deja de recibir avisos o se queda parada al volver a
ella, vuelve a la general: es la única diferencia entre las dos.

Lo que se miró y no se incluye:

- *SchedAssist*: es de OPPO/OnePlus (ColorOS), One UI no lo usa.
- *Input Booster* de Samsung: no se vio que la ROM lo llame; el parche 0059 hace
  ese trabajo.
- `ssg` (planificador de disco de Samsung): la ROM lo pide, pero no se encontró
  su código para 4.19. Se queda con el planificador actual.

## Nodos `/proc/perfmgr/*` (parche 0022): funcionales vs almacén

POX reparte los helpers de estos nodos por sus propios drivers de
fpsgo/GED/display/touch/audio/carga; en 4.19 muchos no existen o tienen
otra API. Para que la capa enlace y los nodos existan, los que no se
pueden cablear con seguridad quedan como **almacén** (el nodo guarda y
devuelve el valor, pero no mueve hardware). Honestidad ante todo:

**🟢 Funcionales (cambian el hardware):**
- `color_mode`, `color_custom`, `true_tone`, `hbm_mode` (vía el motor de
  color portado a `ddp_color.c`: saturación/contraste/brillo reales)
- `kprofiles_mode` / Kprofiles (ya venía de 0001-0003)
- `sched_bore` y los `sched_burst_*` (vía 0009)
- la pista "perf-first" de EARA (`eara_pass_perf_first_hint`, PPM real)
- `set_capacity_margin` (umbral EAS real del scheduler)
- `battery_bypass` (0023): retiene la carga de la batería y corre desde
  VBUS, igual que `/sys/kernel/battery_protection/bypass_mode`
- `battery_limit` (0024): deja de cargar en ese % (50-99; `0`/`100` = sin
  límite), mismo control que `/sys/kernel/battery_protection/charge_limit`
- `charge_watt` (0024): tope real de potencia del cargador (5-18 W); solo
  baja corriente, nunca supera los límites de fábrica/térmicos
- `battery_status` (0024): estado real (`CHARGING`, `BYPASS_MODE`,
  `CHARGE_LIMIT_REACHED`, `THERMAL_GUARD_ACTIVE`, ...)
- `fast_charge` (0024): carga rápida por USB de datos (PC): 900 mA en vez de
  500 mA. Siguen aplicando los límites térmicos/JEITA y `charge_watt`.
  Apagado por defecto
- `touch_game_mode`, `touch_sensitivity` (0-3), `dt2w` (0024): mismo camino
  que usa el HAL de Xiaomi (touchfeature). El driver del panel valida el
  valor (NT36672A/FTS8719 aceptan sensibilidad 0-2)
- `vibrator_strength` (0024): código VOSEL del PMIC (0-13); solo usa códigos
  documentados y nunca supera el máximo de fábrica del DT (puede bajar la
  vibración, no subirla por encima de stock)
- `torch_brightness` (0024): `0` apaga, `1-255` → 3 niveles de linterna
  (50/75/100 mA por LED). Nunca por encima del nivel de fábrica
- `wakelock_blocker` (0024): activa el bloqueador (ver sección abajo)
- `headphone_gain` (0027): 0-8 dB extra en auriculares, sobre lo que pida
  el HAL de audio; nunca pasa del máximo del propio códec
- `mic_gain` (0027): 0-4 pasos de 6 dB extra en el micro (tope: 24 dB, el
  máximo del PGA). Ambos se aplican en el siguiente cambio de volumen o al
  conectar auriculares / abrir el micro

**🟡 Solo almacén (nodo presente, no mueve hardware en 4.19):**
`pd_min_watt`, `pd_max_watt` (el algoritmo PD de este árbol nunca lee
`pdc_max_watt` al elegir el perfil, así que no hay perilla real detrás;
el tope de potencia que funciona es `charge_watt`), `active_mic`, `dynamic_fsync`, `opp_*_guard`, los `fbt_*` de
rescate de fpsgo y el gaming-boost de GED. Requieren re-portar drivers de
POX (fpsgo/GED/audio) que difieren en 4.19. El tope de OPP por `CPUFREQ_ADJUST` se neutralizó (ese mecanismo de
cpufreq se quitó del core backporteado de este árbol).

## Carga: safety timer activo (parches 0020 + 0023)

0020 quita los fallbacks de 500 mA en el algoritmo de carga (para que un
Type-C o un "rp error" no capen la corriente de forma innecesaria), pero
**NO** desactiva el temporizador de seguridad: 0023 revierte
`CONFIG_MTK_CHARGER_UNLIMITED`, así que tanto el safety timer del IC de
carga como el de software quedan **activos** (comportamiento de fábrica).
No se fuerza 18 W de forma permanente; `fast_charge` (0024) solo sube el
USB de datos de 500 a 900 mA. Aun así vigila la temperatura al cargar.

## Wakelock blocker (parche 0024)

Bloquea wakelocks del kernel por nombre para que no impidan el reposo.
Solo afecta a wakelocks "blandos": los eventos de despertar por hardware
nunca se bloquean. **La lista empieza vacía**, así que activarlo no
bloquea nada hasta que añadas nombres.

```
cat /proc/wakeup_sources                     # nombres y estadísticas (root)
echo "nombre1;nombre2" > /sys/kernel/wakelock_blocker/list
echo 1 > /sys/kernel/wakelock_blocker/enabled  # o /proc/perfmgr/wakelock_blocker
cat /sys/kernel/wakelock_blocker/blocked_count
```

Los nombres deben coincidir exactamente (`wlan` no bloquea `wlan_rx`).
Si bloqueas uno importante pueden retrasarse notificaciones, alarmas o la
red en reposo: si notas algo raro, vacía la lista (`echo > .../list`).

## Compilador e I/O (parche 0025)

- `CONFIG_CC_OPTIMIZE_FOR_PERFORMANCE_O3`: `-O3` en vez de `-O2`, y el
  optimizador de LTO también a nivel 3 (`--lto-O3`).
- `CONFIG_ARM64_TUNE_CORTEX_A55`: `-mcpu=cortex-a55` (ARMv8.2-A + modelo de
  scheduling del A55). Todo lo que habilita lo tiene también el A76, así
  que es seguro en el G90T (2×A76 + 6×A55).
- zram usa `lz4` por defecto (descompresión mucho más rápida que
  `lzo-rle`, para volver antes a apps en segundo plano). Si Android fija
  otro algoritmo al arrancar, manda el de Android.
- `CONFIG_BLK_WBT` + `CONFIG_BLK_WBT_MQ`: limita la escritura en segundo
  plano para que las lecturas sigan respondiendo durante instalaciones o
  copias grandes.
- Planificador de I/O: el de por defecto ya es `mq-deadline`; `bfq` y
  `kyber` también están compilados y se pueden elegir en
  `/sys/block/sdX/queue/scheduler`.

No se tocó: `DEBUG_LIST` (protección anti-exploits que exige la config
base de Android, coste despreciable) ni Polly (el código del kernel casi
no tiene bucles que aproveche y aumenta el riesgo de miscompilación).

## Info de batería (parche 0026)

```
cat /sys/kernel/battery_info/cycle_count          # ciclos de carga
cat /sys/kernel/battery_info/health               # % de salud (p.ej. 92.35)
cat /sys/kernel/battery_info/capacity_full_mah    # capacidad real estimada
cat /sys/kernel/battery_info/capacity_design_mah  # 4500
cat /sys/kernel/battery_info/current_ma           # mismo signo que current_now
cat /sys/kernel/battery_info/voltage_mv
cat /sys/kernel/battery_info/temp                 # °C
cat /sys/kernel/battery_info/soc                  # % mostrado
```

`health` y `capacity_full_mah` dan `unknown` hasta que el fuel gauge haya
calculado el envejecimiento (puede tardar unos ciclos tras flashear).

## Audio: ganancia de auriculares y micro (parche 0027)

```
echo 4 > /proc/perfmgr/headphone_gain   # +4 dB en auriculares (0-8)
echo 1 > /proc/perfmgr/mic_gain         # +6 dB en el micro (0-4)
```

Se suma a lo que pide Android, recortado al rango del códec. Subirlo mucho
puede saturar (distorsión) con auriculares de baja impedancia o en
grabaciones con mucho ruido; vuelve a `0` para el comportamiento stock.

## Governors de CPU (parches 0028 + 0029)

schedutil sigue siendo el governor por defecto y Kprofiles sigue ajustando
sus `rate_limit`. Tunables nuevos en
`/sys/devices/system/cpu/cpufreq/policy*/schedutil/`:

| Tunable | Por defecto | Qué hace |
|---|---|---|
| `freq_margin` | `25` | Margen (%) sobre la carga al elegir frecuencia. `25` = stock (1.25×). Menos = más ahorro, más = más respuesta (0-100) |
| `hispeed_load` | `90` | % de carga a partir del cual salta a `hispeed_freq` (1-100) |
| `hispeed_freq` | `0` (apagado) | Frecuencia (kHz) a la que salta de golpe con carga alta. Se ignora en el modo batería de Kprofiles |
| `iowait_boost_enable` | `1` | `0` desactiva el boost de frecuencia al esperar I/O (ahorra batería) |

Ejemplo (subir rápido en los A76 al tocar la pantalla):
```
cat /sys/devices/system/cpu/cpufreq/policy6/scaling_available_frequencies
echo 1800000 > /sys/devices/system/cpu/cpufreq/policy6/schedutil/hispeed_freq
```

También se compila `conservative` (además de schedutil, ondemand,
powersave, userspace y performance).

## Red (parche 0029)

- qdisc por defecto `fq_codel` (menos *bufferbloat* que `pfifo_fast`);
  `cake`, `pie` y `fq` se pueden elegir con `tc`.
- Algoritmos TCP extra: `westwood`, `htcp`, `hybla`, `vegas`, `veno`,
  `illinois`, `yeah`, `lp`. `bbr` sigue por defecto. Para cambiar:
  ```
  cat /proc/sys/net/ipv4/tcp_available_congestion_control
  echo westwood > /proc/sys/net/ipv4/tcp_congestion_control
  ```

## Carga inteligente (parche 0030)

Todo en `/sys/kernel/battery_protection/`:

```
echo 80 > charge_limit     # deja de cargar al 80 % (50-99; 0/100 = sin límite)
echo 75 > charge_resume    # vuelve a cargar al bajar al 75 % (20-99; 0 = límite-5)
echo 1  > thermal_guard    # para de cargar si la batería se calienta
echo 42 > temp_limit       # ... a partir de 42 °C (30-55)
echo 38 > temp_resume      # ... y sigue al bajar a 38 °C (25-54; 0 = límite-2)
cat status                 # p.ej. CHARGE_LIMIT_REACHED (80%, resume at 75%)
```

Un `charge_resume` mayor o igual que el límite se ignora (usa límite-5).
Por debajo del 20 % siempre carga. Con `charge_resume` muy por debajo del
límite el móvil se queda más tiempo enchufado sin cargar; es normal.
Los valores no se guardan al reiniciar: ponlos en un script de arranque
(p.ej. `service.sh` de un módulo de KernelSU).

### Perfiles de carga (parche 0040)

```
echo salud  > /sys/kernel/battery_protection/charge_profile
echo normal > /sys/kernel/battery_protection/charge_profile
echo rapida > /sys/kernel/battery_protection/charge_profile
cat /sys/kernel/battery_protection/charge_profile   # p.ej. health [normal] fast custom
```

| Perfil | Límite | Reanuda | Potencia | Guardia térmica | USB de PC |
|---|---|---|---|---|---|
| `salud` / `health` | 80 % | 75 % | 10 W | sí, 40 °C (sigue a 37 °C) | 500 mA |
| `normal` | sin límite | — | 18 W | no (solo las del sistema) | 500 mA |
| `rapida` / `fast` | sin límite | — | 18 W | sí, 48 °C (sigue a 45 °C) | 900 mA |

En el cargador de pared, `rapida` carga igual de rápido que `normal`: el
máximo de este móvil ya son 18 W. Solo cambia en un puerto USB de PC
(900 mA en vez de 500 mA), y además añade una guardia térmica. Si después
cambias un valor a mano, se lee `[custom]`.

## Color de pantalla (parche 0041)

```
cd /sys/kernel/display_color
echo 240 > blue          # rojo/verde/azul: 0-256 (256 = normal)
echo 120 > saturation    # 0-200 % (100 = normal, 0 = blanco y negro)
echo 0   > hue           # tono: -180..180 grados (0 = normal)
cat status               # valores y matriz resultante
```

Usa el corrector de color del hardware (CCORR) de MediaTek, en la etapa
de matriz RGB que el driver ya tenía y que nadie usaba. Android sigue
aplicando encima su propia matriz (luz nocturna, modos de color), así que
las dos cosas funcionan a la vez. Se mantiene al apagar y encender la
pantalla, pero no al reiniciar (usa el módulo Begonia Tweaks). No hay
contraste: el CCORR solo multiplica y no puede sumar un desplazamiento.
Si al cambiar valores no ves nada, la ROM tiene el CCORR en bypass;
avisa con `cat status`.

## Módulo Begonia Tweaks (guardar ajustes)

Ninguno de estos nodos recuerda su valor al reiniciar. El módulo de
KernelSU `begonia_tweaks` aplica al arrancar lo que pongas en
`/data/adb/begonia_tweaks.conf`, que se crea al instalarlo con todo vacío,
es decir, sin tocar nada. Rellena solo lo que quieras, por ejemplo:

```
charge_profile=salud
cpu_saver_big_max=1300
color_saturation=115
```

**WebUI (v3):** en KernelSU, pestaña Módulos, toca el módulo Begonia Tweaks
para abrir su panel. Está en español e inglés (selector arriba a la
derecha) y tiene tres pantallas: **Datos** (batería, carga de cada núcleo,
temperatura y relojes de la CPU, GPU, memoria y consumo; se renueva cada
3 s mientras está abierta), **Ajustes** (CPU, GPU, Batería, Pantalla y
Otros) e **Info** (versiones y lo que se aplicó en el último arranque).

La v3 añade estos controles: governor, margen de schedutil e impulso de
E/S, BORE, techo de GPU 806/850/900, 900 mA desde un PC, bloqueador de
wakelocks, colores vivos, sensibilidad táctil, doble toque, fuerza de la
vibración, linterna (no se guarda), TCP, cola de E/S y swappiness. No tiene
controles para `hbm_mode`, `pd_*_watt`, `active_mic` ni `dynamic_fsync`,
porque esos nodos solo guardan el número y no cambian nada. Cada cambio se
aplica al momento y se guarda en el `.conf` para el siguiente arranque.

Para aplicarlo sin reiniciar: `su -c sh /data/adb/modules/begonia_tweaks/apply.sh`.
El resultado se guarda en `/data/adb/begonia_tweaks.log` (OK, FAIL si el
valor está fuera de rango, SKIP si el kernel no tiene ese nodo).

## Ahorro de batería

### Tope de CPU en modo batería (parche 0038)

Cuando Kprofiles está en modo batería, los núcleos quedan limitados. Ese
modo se activa solo al apagar la pantalla, y también si lo eliges tú
(`echo 1 > /sys/kernel/kprofiles/kp_mode`). En los demás modos
no hay tope.

```
cat /sys/kernel/cpu_saver/status
echo 1500 > /sys/kernel/cpu_saver/little_max   # A55, MHz (0 = sin tope)
echo 1400 > /sys/kernel/cpu_saver/big_max      # A76, MHz (0 = sin tope)
echo 0 > /sys/kernel/cpu_saver/enabled         # desactivar
```

Con la pantalla apagada ahorra en las sincronizaciones y la música en
segundo plano. Si eliges el modo batería con la pantalla encendida, la
interfaz irá algo más lenta. El modo batería también limita la GPU
(parche 0037).

### Monitor de consumo (parche 0039)

```
cat /sys/kernel/battery_monitor/status
```
```
since unplug: 5h10m, 100% -> 71%
screen on:  1h32m, -21% (13.6%/h)
screen off: 3h38m, -8% (2.2%/h), deep sleep 94%
deep sleep since boot: 81%
```

Cuenta desde la última vez que desenchufaste: con la pantalla encendida y
con la pantalla apagada, cuánto se gastó y a qué ritmo. "deep sleep" es
el porcentaje del tiempo con la pantalla apagada en que el móvil estuvo
dormido de verdad. Si baja de ~85 % y el gasto en reposo supera ~1,5 %/h,
algo lo está despertando (míralo con el wakelock blocker). Hay nodos
sueltos (`screen_on_rate`, `screen_off_rate`, `deep_sleep`…) para scripts
o widgets. `echo 1 > reset` empieza de cero. No consume nada: solo
cuenta al encender/apagar la pantalla, al enchufar y al leer.

## Overclock de pantalla (parche 0031) ⚠️

```
echo 66 > /sys/kernel/display_oc/refresh_rate   # 60-70 Hz
cat /sys/kernel/display_oc/pll_clock            # reloj DSI en uso (stock 553)
echo 60 > /sys/kernel/display_oc/refresh_rate   # volver a stock
```

Sube el reloj DSI del panel en proporción (66 Hz → 608, 70 Hz → 645) usando
el mismo cambio de reloj en caliente que ya trae el driver. Se puede
comprobar con una app de test de refresco (p.ej. testufo.com).

- **No es persistente**: cada arranque empieza en 60 Hz. Si la pantalla
  parpadea, se ve con rayas o se queda en negro, escribe `60` (por adb) o
  reinicia. Para dejarlo fijo, ponlo en el `service.sh` de un módulo solo
  cuando hayas probado que tu panel lo aguanta.
- Depende del panel (Tianma/CSOT NT36672A o EBBG FT8719): cada unidad
  aguanta un máximo distinto. Sube de 1 en 1 o de 2 en 2.
- Android solo lee el refresco al arrancar. Con 0032, si el valor se
  aplica en `post-fs-data` (módulo `display_oc` v2), Android ve 66 Hz y
  dibuja a ese ritmo. Cambiarlo con el sistema ya arrancado solo cambia el
  panel: hay que reiniciar para que Android lo vea.
- Un reloj MIPI más alto puede causar algo de interferencia con la señal
  móvil en algunas bandas, y gasta un poco más de batería.

## SUSFS: no incluido (por ahora)

La rama de SUSFS para 4.19 (`susfs4ksu` `kernel-4.19`, última de feb 2025)
necesita dos partes: los hooks del kernel (6 de sus 19 ficheros no
aplican en este árbol y habría que portarlos) y un parche para KernelSU que
reciba sus comandos por `prctl`. la rama `legacy` de KernelSU-Next ya no tiene
ese canal (usa su propio *supercall*) ni soporte SUSFS, así que el parche
de KernelSU no sirve tal cual y habría que portarlo a mano, sin poder
probarlo. Mientras tanto, KernelSU ya trae desmontaje de módulos por
app (*kernel umount*) y ocultación de SELinux desde el manager.

## Lo de POX que NO se portó a esta rama

- **APUSYS** (hardening `ebd5f75b9`): el midware APUSYS no se compila en
  begonia (`CONFIG_MTK_APUSYS_SUPPORT` no está activo), así que el parche
  no tendría efecto.
- **Motor de calibración de silicio/batería** (`5e568a251`): es un
  añadido de 400 líneas a `performance/gaming_mode.c`, archivo que no
  existe en 4.19 (perfmgr está reestructurado; este árbol usa Kprofiles).
- Los refactors grandes del charger (`ce6e62bc2`, `e21472c88`)
  reescriben el algoritmo completo sobre la base 4.14; 0020 porta su
  efecto (18 W, sin clamps de 500 mA) de forma mínima y revisable.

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

### `/sys/kernel/gpu` (parche 0037)

Interfaz con los nombres que usan los kernel managers (Franco Kernel
Manager, SmartPack, etc.). Todos los relojes en MHz:

```
cat /sys/kernel/gpu/gpu_model        # Mali-G76 MC4
cat /sys/kernel/gpu/gpu_busy         # carga actual (%)
cat /sys/kernel/gpu/gpu_clock        # frecuencia actual
cat /sys/kernel/gpu/gpu_freq_table   # frecuencias disponibles
echo 600 > /sys/kernel/gpu/gpu_min_clock   # mínimo (0 = sin mínimo)
echo 700 > /sys/kernel/gpu/gpu_max_clock   # máximo (0 = sin tope)
cat /sys/kernel/gpu/status           # resumen de todo
```

El valor se ajusta a la frecuencia real más cercana (el mínimo hacia
arriba, el máximo hacia abajo). El gobernador sigue siendo el GED: el
mínimo y el máximo solo acotan sus decisiones, y el límite térmico del
GED manda sobre todo esto.

**Kprofiles** (`kprofiles_link`, activado por defecto):

| Modo Kprofiles | GPU |
|---|---|
| batería | tope en `kprofiles_battery_max` (720 MHz) y sin boost al tocar |
| equilibrado / desactivado | stock |
| rendimiento | mínimo en `kprofiles_performance_min` (520 MHz) |

**Boost al tocar** (`touch_boost`, activado por defecto): al tocar la
pantalla el mínimo sube a `touch_boost_freq` (570 MHz) durante
`touch_boost_ms` (150 ms, se renueva mientras sigas tocando). Ayuda en
los primeros frames de un scroll, cuando el GED aún no ha subido.

```
echo 0   > /sys/kernel/gpu/touch_boost          # desactivar
echo 650 > /sys/kernel/gpu/touch_boost_freq     # MHz
echo 300 > /sys/kernel/gpu/touch_boost_ms       # 20-2000 ms
echo 0   > /sys/kernel/gpu/kprofiles_link       # ignorar Kprofiles
```

Se combinan así: gana el mínimo más alto y el máximo más bajo, y si
chocan gana el máximo. Ojo: la PowerHAL también puede escribir en
`/sys/kernel/ged/hal/custom_boost_gpu_freq`; el último en escribir manda
hasta el siguiente cambio aquí.

## Reparación de IMEI (pox-imei-fixer y mtk_imei)

Cada build genera `md_patcher-<uname -r>.ko` compilado contra ese mismo
kernel (vermagic y CRCs de `MODVERSIONS` exactos). Está en el artefacto
`md_patcher-<versión>` y dentro del zip, en la carpeta
`pox-imei-fixer/` (AnyKernel3 no la flashea).

El mismo `.ko` sirve para las dos herramientas. El de 4.14 que trae mtk_imei
también carga: el árbol base ignora la versión de los módulos y recoloca
`init` y `exit` en `struct module` (commit `c3cd60eed`, hecho para esto). En un
teléfono con Lunaris encontró la clave del módem y la cambió.

- **[pox-imei-fixer](https://github.com/POX-project/pox-imei-fixer)**:
  copia el `.ko` a `data/begonia/` y genera el paquete (`./mtk_imei.sh`).
  Su `pick_module.sh` lo elige por coincidencia exacta con `uname -r`.
- **[timjosten/mtk_imei](https://github.com/timjosten/mtk_imei)** (el
  original): copia el `.ko` a `data/begonia/` como
  `md_patcher-<versión>.ko` y pon esa misma `<versión>` (el `uname -r`,
  p. ej. `4.19.325-cip137-st21-Supreme+`) en el campo `kernel` de
  `config.txt`, con `patch_cert` en 1. El tool lo mete en el zip como
  `vendor/lib/modules/md_patcher.ko` y lo carga por su `md_patcher.rc`.
  Con el `4.14.186` que viene por defecto también funciona.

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
