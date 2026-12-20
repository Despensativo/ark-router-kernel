#!/bin/sh
# Shared POSIX build helpers for ARK Router Kernel (mediatek/filogic 16 MB SPI-NOR guards,
# ARK flavor selection, SPI-NOR image size ceiling gate, and verified einat-ebpf bundling).
# Sourced by scripts/build-core-local.sh, scripts/build-model-local.sh, and .github/workflows/.

ARK_EINAT_VER="${ARK_EINAT_VER:-v0.2.0}"
ARK_EINAT_SHA256="${ARK_EINAT_SHA256:-72a748569ba37601a379ce795e0faf73c8c871bfc7f17231ea06c6da911db4c3}"
ARK_EINAT_URL="${ARK_EINAT_URL:-https://github.com/EHfive/einat-ebpf/releases/download/${ARK_EINAT_VER}/einat-static-aarch64-unknown-linux-musl}"

# Return 0 if profile/mode/filename or preset targets a 16 MB SPI-NOR Filogic board.
# Matches all 8 OpenWrt 25.12.6 mediatek/filogic <=16 MB SPI-NOR profiles (verified from
# target/linux/mediatek/image/filogic.mk) plus any *16mb* or wr3000-v* 16 MB profile/preset,
# while deliberately excluding >=64 MB SPI-NAND models (cudy_wr3000h/s/e/p/u-v1, wavlink_wl-wn586x3b).
ark_is_16mb_target() {
	_ark_p="${1:-}"
	_ark_pr="${2:-}"
	case "$_ark_pr" in
		*16mb*|wr3000|wr3000-*) return 0 ;;
	esac
	case "$_ark_p" in
		*16mb*|wr3000|wr3000-*|\
		*cudy_wr3000-v*|*cudy_re3000-v*|\
		*kebidumei_ax3000-u22*|*totolink_x6000r*|\
		*wavlink_wl-wn586x3|*wavlink_wl-wn586x3-*|\
		*wavlink_wl-wn573hx3*|*widelantech_wap430x*|*yuncore_ax835*)
			return 0
			;;
	esac
	return 1
}

# Select luci-app-ark-router flavor safely: NEVER return "full" for 16 MB targets (even on clean preset).
ark_select_flavor() {
	_ark_p="${1:-}"
	_ark_pr="${2:-}"
	case "$_ark_pr" in
		ap-16mb*|*-ap)
			echo "ap"
			return 0
			;;
	esac
	if ark_is_16mb_target "$_ark_p" "$_ark_pr"; then
		echo "lite"
	else
		echo "full"
	fi
}

# Return 0 if an extracted OpenWrt ImageBuilder directory was compiled with CONFIG_KERNEL_DEBUG_INFO_BTF=y.
ark_ib_has_btf() {
	_ark_ib="$1"
	[ -f "$_ark_ib/.config" ] && grep -qx 'CONFIG_KERNEL_DEBUG_INFO_BTF=y' "$_ark_ib/.config"
}

# Print "<mtd_max_bytes> <safe_ceiling_bytes>" (preserving >= 1.5 MiB /overlay headroom) for 16 MB SPI-NOR boards.
ark_16mb_mtd_budget() {
	case "${1:-}" in
		*totolink_x6000r*|*wavlink_wl-wn573hx3*|*yuncore_ax835*)
			# IMAGE_SIZE := 14336k (14,680,064 B) -> leave >= 1.5 MiB (1,572,864 B) for JFFS2 /overlay
			echo "14680064 13107200"
			;;
		*widelantech_wap430x*)
			# IMAGE_SIZE := 14784k (15,138,816 B) -> leave >= 1.5 MiB for JFFS2 /overlay
			echo "15138816 13565952"
			;;
		*kebidumei_ax3000-u22*)
			# IMAGE_SIZE := 14848k (15,204,352 B) -> leave >= 1.5 MiB for JFFS2 /overlay
			echo "15204352 13631488"
			;;
		*)
			# IMAGE_SIZE := 15424k (15,794,176 B: cudy_wr3000-v1, cudy_re3000-v1, wavlink_wl-wn586x3, generic 16 MB)
			# Safe ceiling: 13.5 MiB (14,155,776 B) -> leaves >= 1,600 KiB (~1.56 MiB) for JFFS2 /overlay
			echo "15794176 14155776"
			;;
	esac
}

# Verify 16 MB SPI-NOR image size budget when binary/profile/preset is 16 MB; no-op for >= 32 MB targets.
ark_check_16mb_image_size() {
	_ark_bin="$1"
	_ark_prof="${2:-}"
	_ark_preset="${3:-}"
	_ark_bn="$(basename "$_ark_bin")"
	if ! ark_is_16mb_target "$_ark_bn" "$_ark_preset" && ! ark_is_16mb_target "$_ark_prof" "$_ark_preset"; then
		return 0
	fi
	[ -f "$_ark_bin" ] || return 0
	_ark_sz="$(wc -c < "$_ark_bin" | tr -d ' ')"
	_ark_budget="$(ark_16mb_mtd_budget "$_ark_bn")"
	_ark_mtd_max="${_ark_budget%% *}"
	_ark_ceil="${_ark_budget#* }"
	_ark_free_ovl=$(( (_ark_mtd_max - _ark_sz) / 1024 ))
	echo "[INFO] 16 MB SPI-NOR flash budget (${_ark_bn}): $((_ark_sz / 1024)) KiB / $((_ark_mtd_max / 1024)) KiB (ceiling: $((_ark_ceil / 1024)) KiB, projected /overlay free: ~${_ark_free_ovl} KiB)"
	if [ "$_ark_sz" -gt "$_ark_ceil" ]; then
		echo "FATAL: ${_ark_bn} ($((_ark_sz / 1024)) KiB) exceeds $((_ark_ceil / 1024)) KiB safe 16 MB SPI-NOR ceiling (< 1.5 MiB /overlay left)!" >&2
		return 1
	fi
	return 0
}

_ark_sha256_verify() {
	_ark_hash="$1"
	_ark_file="$2"
	if command -v sha256sum >/dev/null 2>&1; then
		printf '%s  %s\n' "$_ark_hash" "$_ark_file" | sha256sum -c -
	elif command -v shasum >/dev/null 2>&1; then
		printf '%s  %s\n' "$_ark_hash" "$_ark_file" | shasum -a 256 -c -
	else
		echo "ERROR: Neither sha256sum nor shasum found to verify $_ark_file" >&2
		return 1
	fi
}

# Fetch, SHA-256 verify, and stage einat-ebpf (static aarch64) into <dst_files_dir>/usr/bin/einat
# ONLY for >= 32 MB Filogic builds. Always skips 16 MB SPI-NOR targets.
ark_bundle_einat() {
	_ark_src_files="$1"
	_ark_dst_files="$2"
	_ark_cache_dir="$3"
	_ark_prof="$4"
	_ark_preset="${5:-}"

	if ark_is_16mb_target "$_ark_prof" "$_ark_preset"; then
		return 1
	fi

	mkdir -p "$_ark_cache_dir"
	_ark_einat_cache="${_ark_cache_dir}/einat-${ARK_EINAT_VER}-aarch64"
	if [ ! -f "$_ark_einat_cache" ] || ! _ark_sha256_verify "$ARK_EINAT_SHA256" "$_ark_einat_cache" >/dev/null 2>&1; then
		echo "[INFO] Fetching verified einat-ebpf ${ARK_EINAT_VER} (aarch64 static)..."
		curl -fsSL "$ARK_EINAT_URL" -o "${_ark_einat_cache}.tmp"
		_ark_sha256_verify "$ARK_EINAT_SHA256" "${_ark_einat_cache}.tmp"
		mv -f "${_ark_einat_cache}.tmp" "$_ark_einat_cache"
		chmod 0755 "$_ark_einat_cache"
	fi

	rm -rf "$_ark_dst_files"
	mkdir -p "$_ark_dst_files"
	if [ -n "$_ark_src_files" ] && [ -d "$_ark_src_files" ]; then
		cp -a "$_ark_src_files/." "$_ark_dst_files/"
	fi
	mkdir -p "$_ark_dst_files/usr/bin"
	cp -f "$_ark_einat_cache" "$_ark_dst_files/usr/bin/einat"
	chmod 0755 "$_ark_dst_files/usr/bin/einat"
	echo "[OK] Bundled verified /usr/bin/einat (${ARK_EINAT_VER}) for ${_ark_prof} (${_ark_preset:-default})"
	return 0
}
