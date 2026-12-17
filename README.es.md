<p align="center">
  <img src="docs/assets/ark-kernel-banner.jpg" alt="ARK Router Kernel — Surgical OpenWrt 25.12 / Linux 6.12 Builder" width="100%">
</p>

<div align="center">

# ARK Router Kernel

**Constructor quirúrgico de kernel OpenWrt `25.12.6` (Linux `6.12.112`) para romper el cuello de botella de PPPoE + SQM manteniendo cola justa y latencia A+**

[Português](README.md) | [English](README.en.md) | **Español**

[![OpenWrt 25.12.6](https://img.shields.io/badge/OpenWrt-v25.12.6-00B5E2?style=flat-square)](upstream.env)
[![Linux 6.12.112](https://img.shields.io/badge/Linux-6.12.112--ark2-222222?style=flat-square)](docs/02-patches-cirurgicos.md)
[![Patches 26](https://img.shields.io/badge/Patches-16_Universal_%2B_10_Filogic-16A34A?style=flat-square)](docs/02-patches-cirurgicos.md)
[![License GPL-2.0](https://img.shields.io/badge/License-GPL--2.0-16A34A?style=flat-square)](LICENSE)
[![AI Ready](https://img.shields.io/badge/AI_Porting_Spec-AGENTS.md-7C3AED?style=flat-square)](AGENTS.md)
[![Signed Feed](https://img.shields.io/badge/APK_Kmods-GitHub_Pages_ECDSA-2563EB?style=flat-square)](https://despensativo.github.io/ark-router-kernel/)

</div>

---

## Descarga Directa y Pre-Chequeo Rápido (Validado en Hardware Real)

> **Paso 0 — Ejecuta este pre-chequeo anti-brick por SSH en tu router ANTES de descargar (100% solo lectura):**
> ```sh
> wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
> ```

| Archivo | Tamaño | Quién debe descargarlo | Enlace Directo |
| :--- | :---: | :--- | :--- |
| **Firmware `.bin` — Acer Predator Connect W6x (layout `stock`)** | `29 MB` | **Usuarios finales** (W6x ya con OpenWrt; incluye `luci-app-ark-router-full v2.2.42` + feed nativo GitHub Pages) | **[Descargar `W6x .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.6-ark2-w6x-complete/openwrt-mediatek-filogic-acer_predator-w6x-stock-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.6-ark2-w6x-complete/SHA256SUMS) |
| **Firmware `.bin` — Cudy WR3000 v1 (`16 MB SPI-NOR`, dual AP/Principal)** | `12,8 MB` | **Usuarios finales** (WR3000 v1 ya con OpenWrt; incluye `luci-app-ark-router v2.2.42` + SQM/DoH/usteer/WED + `2,1 MB` libres `/overlay`) | **[Descargar `WR3000 .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.6-ark2-wr3000/openwrt-mediatek-filogic-cudy_wr3000-v1-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.6-ark2-wr3000/SHA256SUMS) |
| **ImageBuilder `.tar.zst`** | `~100 MB` | **Solo desarrolladores** (ensamblar otros perfiles/presets en ~60 s) | [Releases](https://github.com/Despensativo/ark-router-kernel/releases) |
| **Portal y Feed Nativo de `kmods`** | En línea | `catalog.txt`, `kmods-list.txt`, `check.sh` e índice ECDSA para `apk update` | [despensativo.github.io/ark-router-kernel](https://despensativo.github.io/ark-router-kernel/) |

> **¿Otro router o W6x `-ubootmod`?** NO instales el `.bin` anterior (`-stock` y `-ubootmod` son incompatibles). Consulta [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) o entrega [`AGENTS.md`](AGENTS.md) a tu IA.

---

## El Problema Real (y Por Qué Existe Este Kernel)

En conexiones de **500 Mbps a 2 Gbps+** — especialmente en **Fibra PPPoE (+ VLAN)**, pero también en **IPoE/DHCP** o **DOCSIS** — existe un dilema clásico:

- **Sin SQM (o con Hardware Offload/PPE activado):** alcanzas la velocidad máxima, pero la cola FIFO del proveedor se llena. Una sola descarga en Steam, copia de fotos en la nube o streaming 4K dispara el ping de `5 ms` a `+80–200 ms`, causando pérdida de registro de disparos en **juegos competitivos**, *dropped frames* en **directos**, cortes en **videollamadas/VoIP** y lentitud en el Wi-Fi del hogar.
- **Con SQM CAKE en OpenWrt Stock:** el shaper tradicional (`cake` de cola única en `ifb4*`) usa **un único bloqueo de cola (`qdisc_lock`)**, mientras que **PPPoE (`EtherType 0x8864`)** colapsa el RSS de hardware en **1 solo núcleo de CPU**. En routers ARM quad-core (Acer W6x, GL-MT6000 Flint 2), la CPU se satura entre 500 y 650 Mbps — y al 98% de CPU, **el propio router genera bufferbloat**.

> **Estudio técnico profundo:** por qué los ISP siguen usando PPPoE (economía de BNG/RADIUS/CoA, no maldad), cómo otros protocolos (IPoE, DOCSIS, WireGuard, Wi-Fi) también sufren de colas y qué sectores son más afectados: **[`docs/09-estudo-pppoe-filas-e-bufferbloat.md`](docs/09-estudo-pppoe-filas-e-bufferbloat.md)**.

---

## La Solución ARK (`25.12.6-ark2`): Cola Disciplinada Multi-Núcleo + Offload Post-SQM

<p align="center">
  <img src="docs/assets/ark-kernel-datapath.jpg" alt="Comparativa PPPoE + SQM Datapath: OpenWrt Stock vs ARK Kernel ark2" width="100%">
</p>

En lugar de hacer un fork monolítico de OpenWrt, **ARK Router Kernel** aplica **26 parches quirúrgicos** (**16 universales** para cualquier arquitectura OpenWrt `25.12.6` + **10 exclusivos MediaTek Filogic**) sobre el código oficial fijado (`v25.12.6`, `SHA 64900e75`), manteniendo **100% del userspace oficial** (`LuCI`, `firewall4`, `sqm-scripts`, `dnsmasq`, `hostapd`) intacto:

1. **`cake_mq` multi-núcleo en `ifb4*` (`701-03..07`):** rompe el bloqueo único del `qdisc`, repartiendo el shaping CAKE entre los núcleos de CPU.
2. **Software Flow Offloading (SFO) Post-`ifb` (`999-714..717`, `703-01/02`):** el 100% de la descarga pasa **primero** por el shaper (preservando AQM y cola justa) y entra al fast-path del `flowtable` **solo después** (**99,78% de offload post-IFB, 0% de bypass**).
3. **`ifb.direct_xmit=1` + `dsa_gro=1` + `rx_dim_max_us=0` (Filogic):** elimina el re-encolado redundante y agrupa tramas del switch DSA en una sola pasada NAPI — verificado en vivo a `800/720 Mbps` PPPoE con **-81% de softirqs `NET_RX` en el Core 3** (`-51%` en total).
4. **Corrección 802.11r/WPA3 (`PR #23181`) + Integración *Fail-Closed* con [`luci-app-ark-router v2.2.42+`](https://github.com/Despensativo/ark-router):** todos los parámetros nacen apagados al arrancar y permiten cambio en vivo **A/B (`auto` ↔ `off`)** sin reiniciar. Junto con las optimizaciones universales Wi-Fi de `v2.2.42` (`ark_egress_wash`, `tx_burst=0`, `cwmin=31`, `MU-EDCA 8 ms`, `AQL proporcional`), logró **Waveform A+ (5/5 verde, incluido *Low Latency Gaming*) incluso por Wi-Fi 5 GHz (`+0 ms` DL)**.

---

## ¿Qué Solución Elegir Según Tu Escenario?

| Tu Escenario | Solución Recomendada | Motivo |
| :--- | :--- | :--- |
| **Internet hasta ~450–500 Mbps** (Fibra, DOCSIS, Starlink) | **OpenWrt Stock + `luci-app-ark-router v2.2.42` (CAKE)** | Margen de CPU suficiente en stock; obtienes las mejoras universales Wi-Fi A+ sin cambiar el kernel. |
| **Fibra PPPoE o IPoE de 500M a 2 Gbps+ (Juegos + Wi-Fi + Familia)** | **ARK Router Kernel (`25.12.6-ark2`) + `CAKE (cake_mq)` + SFO post-`ifb`** *(recomendado)* | Menor uso de CPU, equidad estricta por dispositivo (`dual-dsthost`/`dual-srchost`) y latencia A+ en cable y Wi-Fi. |
| **Carga Bidireccional Extrema + Prioridad Estricta por Clase/Puerto Gaming** | **ARK Router Kernel (`25.12.6-ark2`) + `ARK HFSC + fq_codel` + SFO post-`ifb`** | `fq_codel` también aprovecha el `ark2` (`direct_xmit`, SFO post-`ifb`, `dsa_gro`); mayor throughput simultáneo (`698/568 Mbps` a `64%` máx. núcleo en `800/690`). |
| **Router Secundario / AP Satélite (16 MB Flash)** | **OpenWrt Stock + `luci-app-ark-router-ap v2.2.42`** | Los AP no hacen NAT/PPPoE/SQM WAN; `-ap` aplica las optimizaciones Wi-Fi A+ manteniendo `/overlay` ligero. |
| **Otro Hardware (`x86_64`, NanoPi, RPi, Qualcomm, W6x `-ubootmod`)** | **Compilar con `generic-only` (16 parches) o `target-filogic` (26 parches)** | Sigue [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) o entrega [`AGENTS.md`](AGENTS.md) a tu IA. |

---

## 1. Antes de Descargar o Flashear: Pre-Chequeo Anti-Brick (Solo Lectura)

Ejecuta por SSH directamente en tu router OpenWrt (**100% solo lectura — no modifica nada**):

```sh
wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
```

Verifica automáticamente:
- **`board_name` exacto** (`ubus call system board`) con **bloqueo anti-brick** frente a incompatibilidades **`-stock` vs. `-ubootmod`**;
- Versión de OpenWrt, TLS al feed firmado y espacio libre en `/tmp` y `/overlay`;
- **Auditoría del 100% de tus `kmod-*` instalados** frente a `kmods-list.txt`, avisando al instante si alguno requiere recompilación;
- Verificación opcional del `.bin` descargado (**`SHA-256` oficial + `sysupgrade -T`**) antes de grabar:
  ```sh
  wget -qO /tmp/ark-check.sh https://despensativo.github.io/ark-router-kernel/check.sh
  sh /tmp/ark-check.sh /tmp/<archivo-sysupgrade.bin>
  ```

> **Regla Anti-Brick:** Requiere OpenWrt ya instalado (`sysupgrade.bin`, nunca instalar desde la interfaz OEM de fábrica). **NUNCA** uses `sysupgrade -F`. Haz copia de seguridad (`sysupgrade -b`) y ten lista la imagen Stock oficial `25.12.6` para volver atrás en < 2 min.

---

## 2. Imágenes Validadas, Feed Nativo de `kmods` y Recompilación

Solo publicamos en Releases **binarios validados en hardware real**:

| Dispositivo / Arquitectura | Estado | Parches | Enlace / Guía |
| :--- | :--- | :--- | :--- |
| **Acer Predator Connect W6x (`acer,predator-w6x-stock`)** | **Validado en Hardware Real** (`v25.12.6-ark2-w6x-complete` + `luci-app-ark-router-full v2.2.42`) | 26 parches (`16` genéricos + `10` Filogic) | [Release `v25.12.6-ark2-w6x-complete`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.6-ark2-w6x-complete) |
| **Cudy WR3000 v1 (`cudy,wr3000-v1`, 16 MB SPI-NOR)** | **Validado en Hardware Real** (`v25.12.6-ark2-wr3000` + `luci-app-ark-router v2.2.42`, `2,1 MB` libres `/overlay`) | 26 parches (`16` genéricos + `10` Filogic) | [Release `v25.12.6-ark2-wr3000`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.6-ark2-wr3000) |
| **QEMU ARM64 (`armsr/armv8`)** | **Validado en VM** (`tainted=0`, `99,78%` offload post-IFB) | 16 parches universales (`generic-only`) | [`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |
| **Otros Filogic** (`W6x -ubootmod`, Flint 2, TUF-AX6000, Cudy WR3000) | Compilable mediante receta (`pilot` / `ImageBuilder`) | 26 parches (`target-filogic`) | [`docs/04-build-offline-e-release.md`](docs/04-build-offline-e-release.md) |
| **Cualquier otro target OpenWrt `25.12.6`** (`x86_64`, NanoPi, RPi, Qualcomm, MT7621/MT7622) | **Soportado compilando `generic-only`** | 16 parches universales | [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) y [`AGENTS.md`](AGENTS.md) |

### `apk update` / `apk add kmod-*` Nativo
- **Paquetes userspace:** descargados nativamente desde el CDN oficial `downloads.openwrt.org/releases/25.12.6/` (`9.860` paquetes validados en vivo con 0 advertencias).
- **`kmods` firmados:** alojados nativamente en **GitHub Pages** (`https://despensativo.github.io/ark-router-kernel/`) y verificados con la clave ECDSA `/etc/apk/keys/ark-kernel.pem` integrada en la ROM.
- **¿Necesitas un `kmod-*` que no está en el feed?** Linux exige un `vermagic` idéntico: nunca fuerces un `kmod` stock; recompila desde este repositorio manteniendo el mismo [`upstream.env`](upstream.env) y cola de parches (`CONFIG_ALL_KMODS=y` o `CONFIG_PACKAGE_kmod-<nombre>=m`).

---

## 3. Especificación para IA y Quickstart 100% Offline

- **Portabilidad asistida por IA:** entrega **[`AGENTS.md`](AGENTS.md)** a tu asistente de código — contiene todas las invariantes, árbol de decisión (`generic-only` vs `target-filogic`), tabla `arch_pkg`, puertas `unsquashfs4` y reglas anti-brick.
- **Índice completo de documentación:** [`docs/INDEX.md`](docs/INDEX.md) (`01` Arquitectura → `09` Estudio Profundo PPPoE y Bufferbloat).

```sh
# 1. Generar clave ECDSA prime256v1 (una sola vez; NUNCA subir private-key.pem)
sh scripts/setup-signing-key.sh

# 2. Compilar 100% offline (macOS Apple Silicon con Colima/Docker o Linux nativo)
sh scripts/build-core-local.sh w6x-complete   # Espejo validado Acer W6x stock (~113 kmods)
# o: sh scripts/build-core-local.sh pilot     # Build unificado Filogic con TODOS los ~1.106 kmods

# 3. Ensamblar cualquier otro perfil Filogic en ~60 s (sin recompilar kernel)
sh scripts/build-model-local.sh out/<tag>/release/ark-imagebuilder-*.tar.zst <profile> router-full

# 4. Publicar feed firmado en GitHub Pages + GitHub Release (0 min de Actions)
sh scripts/publish-local-release.sh <tag> --sync-gh-pages
```
