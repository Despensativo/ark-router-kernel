# AGENTS.md — AI-Readable Architecture, Porting & Verification Spec (`ark-router-kernel`)

This specification allows any AI coding agent (Antigravity, Claude Code, Codex, Cursor, Gemini CLI) or systems engineer to inspect, audit, build, or port **ARK Router Kernel** to **any OpenWrt `25.12.7` (Linux `6.12`) device/architecture** safely, deterministically, and without bricking hardware.

---

## 1. Repository Identity & Non-Negotiable Invariants

- **Model:** Thin Surgical Kernel Builder pinned to official OpenWrt upstream ([`upstream.env`](upstream.env): `OPENWRT_TAG=v25.12.7`, `OPENWRT_SHA=9b2171e9c4934faed2e074f9075c26686b55b505`, `LINUX_VERSION=6.12.122`, `ARK_KERNEL_REV=ark6`).
- **NEVER fork userspace:** `firewall4`, `nftables`, `libnftnl`, `luci`, `sqm-scripts`, `dnsmasq`, `hostapd`/`wpad`, `bridger` MUST stay 100% stock from official `downloads.openwrt.org/releases/25.12.7/`.
- **Fail-closed defaults:** All custom offload/datapath `module_param` knobs (`nf_flow_table.sqm_compat`, `ifb.nf_ingress`, `ifb.direct_xmit`, `mtk_eth.dsa_gro`) boot as `0` (`N`). Userspace (`luci-app-ark-router >= v2.2.41`) detects capabilities via `/sys/kernel/ark_caps` (fallback ROM `/usr/lib/ark-kernel/caps` bound strictly to `uname -r`) and toggles them at runtime (`auto` vs `off`).
- **Offline-first / zero CI cost:** `.github/workflows/` MUST stay strictly manual `workflow_dispatch` (never `push`, `pull_request`, or `schedule`). Publishing uses `scripts/publish-local-release.sh <rel_tag> --sync-gh-pages`.
- **Secrets hygiene:** NEVER commit `private-key.pem` or any credentials. Only public key `files-common/etc/apk/keys/ark-kernel.pem` (`0644`) is tracked.
- **Anti-soft-brick container hygiene:** Always enforce `umask 022` before OpenWrt builds and run the `unsquashfs4 -ll` permission gate (zero `0700` dirs outside `/root` and `/etc/ssl/private`; zero `0600`/`0700` in `/www`, `/usr/share/{luci,rpcd,ucode}`, `/etc/apk/keys`, `/etc/{passwd,group,openwrt_release}`).
- **Anti-brick flash policy:** NEVER mix partition layouts (`-stock` vs `-ubootmod`), NEVER run or recommend `sysupgrade -F`, NEVER flash `ARK Router Kernel` onto 16 MB dumb/satellite APs, and ALWAYS verify via `scripts/ark-kernel-check.sh` + `SHA256SUMS` + `sysupgrade -T`.

---

## 2. Two-Layer Patch Architecture (Universal vs. Filogic)

`scripts/apply-patches.sh <openwrt_dir> <scope> [--dry-run]` enforces strict separation:

| Scope | Patches Applied | Target Applicability | Key Capabilities |
| :--- | :--- | :--- | :--- |
| **`generic-only`** | **19 patches** in `patches/generic/` (`kernel-6.12/backport`, `kernel-6.12/hack`, `mac80211/subsys`) | **ANY OpenWrt `25.12.7` / Linux `6.12` target** (`x86/64`, `armsr/armv8`, `rockchip/armv8`, `bcm27xx`, `qualcommax`, `mediatek/mt7622`, `ramips/mt7621`, etc.) | `650-v7.2` PPPoE GRO/GSO, `cake_mq` on `ifb*` + tin-override fix + cached `q->timer_slack` + per-tin `prandom` (`701-03..10`), SFO post-`ifb` + `direct_xmit` (`999-714..717`), flowtable `MAXACK`/`CLOSING` (`703-01/02`), DSA NAPI (`999-723`), fraglist `truesize` (`999-729`), `/sys/kernel/ark_caps` (`999-999`, `ark_rev=6`, `cake_timer_slack=1`, `#ifdef` guarded), 802.11r/WPA3 `PR #23181` (`400-wifi-mac80211`). |
| **`target-filogic`** | **29 patches** (`19` generic + **10 Filogic** in `patches/target-filogic/{kernel-6.12,kconfig}/`) + `CONFIG_KERNEL_CFLAGS="-mtune=cortex-a53"` | **ONLY `mediatek/filogic`** (`MT7981B`, `MT7986A/B`, `MT7987A`, `MT7988A`) | All generic gains + `HZ=250`/`PREEMPT_VOLUNTARY=y` (`001-filogic-hz250-preempt-voluntary`), `spi-mt65xx` timeout race fix (`995-06`), `mtk_eth_soc` 4-queue WAN TX (`999-9915`), RX descriptor/DMA opt (`990-11..13`), `rx_dim_max_us` (`990-14` 0-fuzz — runtime MUST keep `0`!), `dsa_gro` (`990-19` — runtime sets `1`), `mtk_wed` (`995-04/05`). |

---

## 3. Deterministic Decision Tree for AI Agents Porting to a New Device

When asked to port or build `ark-router-kernel` for a device `<MODEL>`:

1. **Identify exact target, subtarget, profile, CPU arch, and flash size** (from user's `ubus call system board` or OpenWrt `25.12.6` target tree):
   - Extract `board_name` (e.g. `acer,predator-w6x-ubootmod` → profile `acer_predator-w6x-ubootmod`).
   - Confirm layout (`-stock` vs `-ubootmod`, `NAND`/`eMMC` vs `16 MB SPI NOR`).
   - If device is a **16 MB SPI Dumb AP**, STOP and recommend OpenWrt Stock + `luci-app-ark-router-ap` instead of a custom kernel.
2. **Select patch scope & `CONFIG_KERNEL_CFLAGS`:**
   - If `target/subtarget == mediatek/filogic`: use `SCOPE=target-filogic` and `CONFIG_KERNEL_CFLAGS="-mtune=cortex-a53"`.
   - For **ANY other target**: use `SCOPE=generic-only` and **DO NOT** set `-mtune=cortex-a53` unless the target CPU is Cortex-A53.
3. **Select preset & `kmods` policy:**
   - Flash `>= 64 MB` (`NAND`/`eMMC`/`x86`): base preset `presets/router-full.pkgs` (or `w6x-73-1-complete.pkgs` for W6x full mirror).
   - Flash `16 MB SPI` (main router only): base preset `presets/router-lite-16mb.pkgs` and verify SquashFS leaves `>= 2 MB` free in `/overlay`.
   - For public multi-model feeds or when user needs extra `kmod-*`: enable `CONFIG_ALL_KMODS=y` so every `kmod-*` shares the exact same `vermagic`.
   - If user needs a specific missing/out-of-tree `kmod-*`: add `CONFIG_PACKAGE_kmod-<name>=m` to the `.diffconfig` and rebuild against the **exact same `upstream.env` + patch queue**.
4. **Select `arch_pkg` for `scripts/gen-distfeeds.sh`:**
   - `mediatek/filogic` → `aarch64_cortex-a53`
   - `x86/64` → `x86_64`
   - `rockchip/armv8` / `armsr/armv8` → `aarch64_generic`
   - `bcm27xx/bcm2711` / `bcm2712` → `aarch64_cortex-a72` / `aarch64_cortex-a76`
   - `qualcommax/ipq807x` / `ipq60xx` → `aarch64_cortex-a53`
   - `ramips/mt7621` → `mipsel_24kc`
   *(Note: `gen-distfeeds.sh` automatically omits `mtk_wan_tx_mq` from `/usr/lib/ark-kernel/caps` whenever `TARGET != mediatek` or `SUBTARGET != filogic`.)*
5. **Mandatory Verification Gates (Zero False Positives):**
   - `sh scripts/apply-patches.sh <openwrt_dir> <scope> --dry-run` exits `0` with zero fuzzy hunks.
   - `unsquashfs4 -ll` permission gate passes (`0` bad `0700`/`0600` paths) AND `etc/apk/repositories.d/distfeeds.list` + `etc/apk/keys/ark-kernel.pem` + `usr/lib/ark-kernel/caps` are verified inside the SquashFS.
   - `SHA256SUMS` verified (`sha256sum -c`).
   - For `generic-only` changes: validate boot + `iperf3` + `cake_mq` + `flowtable` + `direct_xmit=1` + `tc qdisc change` + FIN/RST in QEMU ARM64 (`docs/05-validacao-vm-e-qa.md`) with `tainted=0` and clean `dmesg`.
   - On target router (before flashing): run read-only `scripts/ark-kernel-check.sh [local.bin]` (`board_name` match, `kmods-list.txt` audit, `SHA-256`, `sysupgrade -T`).

---

## 4. Key Files Map (Read Surgically)

| File | Role |
| :--- | :--- |
| `upstream.env` | Single source of truth for pinned OpenWrt tag/SHA, kernel version, `ARK_KERNEL_REV`, and `ARK_KMOD_FEED_BASE` (`https://despensativo.github.io/ark-router-kernel`). |
| `patches/manifest.yaml` | Declarative registry of all 29 patches (`19` generic + `10` Filogic), origins, defaults, and retirement criteria. |
| `scripts/apply-patches.sh` | Deterministic patch applicator (`target-filogic` or `generic-only`, supports `--dry-run`). |
| `scripts/build-core-local.sh` | Offline container/Linux Stage-1 kernel + signed kmods + ImageBuilder + SquashFS permission gate (`w6x`, `w6x-complete`, `pilot`, `flagship`). |
| `scripts/build-model-local.sh` | ~60 s Stage-2 ImageBuilder wrapper for assembling any profile without recompiling the kernel. |
| `scripts/gen-distfeeds.sh` | Generates ROM-only ECDSA public key injection, hybrid `distfeeds.list` (signed GitHub Pages kmods + official OpenWrt userspace), and `/usr/lib/ark-kernel/caps`. |
| `scripts/publish-local-release.sh` | Publishes signed kmod feed + `kmods-list.txt` + `catalog.txt` + `check.sh` to `gh-pages` (`--sync-gh-pages`, 0 Actions minutes) and creates GitHub Releases. |
| `scripts/ark-kernel-check.sh` | POSIX BusyBox `ash` read-only preflight checker (`https://despensativo.github.io/ark-router-kernel/check.sh`). |
| `configs/*.diffconfig` | Reference diffconfigs: `w6x-test.diffconfig`, `filogic.diffconfig` (`ALL_KMODS`, `BTF=y`), `filogic-16mb.diffconfig` / `wr3000-v1.diffconfig` (`BTF=n`), `armsr-vm-test.diffconfig` (`generic-only` template). |
| `presets/*.pkgs` | Package presets: `router-full.pkgs`, `router-lite-16mb.pkgs`, `wr3000-v1-dual.pkgs`, `w6x-73-1-complete.pkgs`, `flagship-models.json`. |
| `docs/01..09*.md` | Full human documentation (architecture, 29 patches, hardware tiers, offline build, VM QA, anti-brick flash/rollback, ADRs, porting guide, PPPoE/bufferbloat engineering study). |
