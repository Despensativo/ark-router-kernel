# 06 — Runbook de Backup, Flash Seguro, Teste A/B e Rollback

Este runbook padroniza a migração segura de **OpenWrt `25.12.6` Stock -> ARK Router Kernel `25.12.6-ark2`** (e o retorno imediato ao Stock em menos de 2 minutos), sem perda de configurações e sem risco de corromper bootloader ou EEPROM Wi-Fi.

---

## 0. Passo Obrigatório Antes de Baixar: Pré-Check Anti-Brick no Roteador

Rode este comando somente leitura no SSH do seu roteador OpenWrt:

```sh
wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
```

Ele confirma automaticamente:
- Se o `board_name` bate com alguma imagem validada (e **bloqueia** automaticamente mistura `-stock` vs. `-ubootmod`);
- Se o OpenWrt, o TLS e o espaço livre em `/tmp` estão prontos;
- Se **todos os seus `kmod-*` instalados** existem no feed assinado do GitHub Pages (ou lista exatamente quais exigiriam recompilação — veja [`08-portar-outros-dispositivos.md`](08-portar-outros-dispositivos.md)).

---

## 1. Regras de Ouro Antes de Qualquer Flash

1. **Requer OpenWrt já instalado** (imagens `sysupgrade.bin`, nunca instalar direto pela interface OEM de fábrica da fabricante).
2. **Nunca** misture layouts de partição (`-stock` só atualiza para `-stock`; `-ubootmod` só atualiza para `-ubootmod`) e **NUNCA** force com `sysupgrade -F`.
3. **Nunca** grave ou sobrescreva partições de bootloader (`BL2`, `FIP`, `u-boot-env`) ou calibração Wi-Fi (`factory`/`Factory`) sem acesso UART serial validado.
4. **Nunca** flasheie `ARK Router Kernel` em **Dumb/Satellite AP** (ex.: `Cudy WR3000 v1` 16 MB em modo AP) — APs devem permanecer no OpenWrt Stock + `luci-app-ark-router-ap`.
5. **Confirme paridade de pacotes e `kmods`:** confira a saída do `check.sh` e compare `/etc/apk/world` do roteador com o `.manifest` da imagem antes do `sysupgrade`.

---

## 2. Procedimento Completo de Backup Pré-Flash (Somente Leitura)

Execute antes do primeiro flash (armazene sempre fora do Git e com permissão `chmod -R go-rwx`):

```sh
BK_DIR="./out/router-backups/$(date +%Y-%m-%d)/acer-w6x"
mkdir -p "$BK_DIR/partitions"

# 1. Backup oficial de configurações + arquivos extras (/etc/config, AdGuardHome, nftables.d)
ssh root@<ROUTER_IP> 'sysupgrade -b -' > "$BK_DIR/sysupgrade-backup.tar.gz"
ssh root@<ROUTER_IP> 'tar -czf - /etc/config /etc/nftables.d /etc/apk/world /etc/apk/repositories.d /etc/adguardhome* 2>/dev/null || true' > "$BK_DIR/etc-full.tar.gz"
ssh root@<ROUTER_IP> 'apk list -I | sort' > "$BK_DIR/apk-installed.txt"
ssh root@<ROUTER_IP> 'cat /etc/apk/world' > "$BK_DIR/apk-world.txt"
ssh root@<ROUTER_IP> 'cat /proc/mtd; echo "---"; ubinfo -a 2>/dev/null || true; uname -a' > "$BK_DIR/system-info.txt"

# 2. Backup somente leitura das partições críticas + kernel/rootfs ativos (Acer W6x)
for pair in "mtd0:bl2" "mtd1:u-boot-env" "mtd2:factory" "mtd3:fip" "mtd4:prod" "mtd5:dual" "mtd6:pot"; do
  dev="${pair%%:*}"; name="${pair#*:}"
  ssh root@<ROUTER_IP> "cat /dev/${dev}ro" > "$BK_DIR/partitions/${dev}-${name}.bin"
done
ssh root@<ROUTER_IP> 'cat /dev/ubi0_0' > "$BK_DIR/partitions/ubi0_0-kernel-live.bin"
ssh root@<ROUTER_IP> 'cat /dev/ubi0_1' > "$BK_DIR/partitions/ubi0_1-rootfs-live.bin"

# 3. Baixar e validar imagem oficial OpenWrt 25.12.6 Stock para rollback imediato
curl -fsSL "https://downloads.openwrt.org/releases/25.12.6/targets/mediatek/filogic/sha256sums" -o "$BK_DIR/official-sha256sums.txt"
curl -fsSL "https://downloads.openwrt.org/releases/25.12.6/targets/mediatek/filogic/openwrt-25.12.6-mediatek-filogic-acer_predator-w6x-stock-squashfs-sysupgrade.bin" \
  -o "$BK_DIR/openwrt-25.12.6-stock-rollback.bin"

# 4. Gerar e validar SHA256SUMS de todo o backup
(cd "$BK_DIR" && find . -type f ! -name SHA256SUMS | sort | sed 's|^\./||' | xargs shasum -a 256 > SHA256SUMS && shasum -a 256 -c SHA256SUMS)
chmod -R go-rwx "$BK_DIR"
```

---

## 3. Executando o `sysupgrade` Seguro (`Keep Settings`)

1. **Valide o checksum e a compatibilidade com o `check.sh` antes de gravar:**
   ```sh
   wget -qO /tmp/ark-check.sh https://despensativo.github.io/ark-router-kernel/check.sh
   sh /tmp/ark-check.sh /tmp/openwrt-mediatek-filogic-acer_predator-w6x-stock-squashfs-sysupgrade.bin
   ```
2. **Envie via LuCI** (*Sistema -> Backup / Flash Firmware -> Flash new firmware image*, mantendo **"Keep settings"** marcado) **ou via SSH (SEM `-F` e SEM `nohup`):**
   ```sh
   sysupgrade -T /tmp/openwrt-mediatek-filogic-acer_predator-w6x-stock-squashfs-sysupgrade.bin && \
   sysupgrade -v /tmp/openwrt-mediatek-filogic-acer_predator-w6x-stock-squashfs-sysupgrade.bin
   ```
   *(O comando `sysupgrade -T` valida integridade e `board_name` antes de gravar.)*
3. **Aguarde 60–90 s** para o reboot completo e reconexão PPPoE/Wi-Fi.

---

## 4. Checklist de Validação Pós-Boot (Primeiros 2 Minutos)

Execute no roteador logo após o boot voltar:

```sh
# 1. Kernel + contrato /sys/kernel/ark_caps + dmesg limpo
uname -a
cat /sys/kernel/ark_caps
dmesg | grep -iE "BUG:|Oops:|Call Trace:|panic|RCU.*stall|taint" || echo "DMESG_CLEAN"

# 2. Estado real do SFO pós-IFB + cake_mq em ifb4* + filas TX em eth1
cat /sys/module/nf_flow_table/parameters/sqm_compat
cat /sys/module/ifb/parameters/nf_ingress
tc -s qdisc show dev ifb4pppoe-wan 2>/dev/null | head -n 20
nft list table inet ark_hybrid_ft 2>/dev/null

# 3. Diagnóstico completo do ARK Router + espaço em /overlay + serviços
/usr/sbin/ark-doctor --json
df -h /overlay
pidof adguardhome usteer hostapd miniupnpd uhttpd
```

### Validação de Performance Real
- Rodar **Waveform Bufferbloat** no cabo e no Wi-Fi 5 GHz (iPhone/Android), observando:
  - Nota **A+** de latência sob carga;
  - Distribuição de CPU por núcleo (`mpstat -P ALL 1` ou `htop` — CPU1/CPU3 devem cair drasticamente em relação ao Stock);
  - Contadores de `tc -s qdisc show dev ifb4pppoe-wan` subindo em múltiplas sub-filas `cake` simultaneamente enquanto `conntrack -L | grep OFFLOAD` confirma fluxos acelerados.

---

## 5. Teste A/B Instantâneo (Sem Reflashear!)

Para comparar **ARK Turbo Kernel** vs. **Modo Stock** em 5 segundos sem reiniciar o roteador:
- No painel LuCI do ARK (`v2.2.41+`): **Rede → SQM/CAKE → Acelerações Kernel ARK**:
  - **`Ativo (Auto)`**: ativa `cake_mq` em `ifb4*` + SFO pós-`ifb` (`sqm_compat=Y`, `ifb.nf_ingress=Y`) + 4 filas TX WAN.
  - **`Pausado (Stock A/B)`**: desliga `sqm_compat=N`, `ifb.nf_ingress=N`, remove `ark_hybrid_ft` e volta o SQM ao comportamento exato do kernel Stock.

---

## 6. Rollback Completo para OpenWrt `25.12.6` Stock (< 2 Minutos)

Caso queira voltar 100% ao firmware oficial do OpenWrt:
1. Flasheie o arquivo salvo em `stock-25.12.6-rollback/openwrt-25.12.6-mediatek-filogic-acer_predator-w6x-stock-squashfs-sysupgrade.bin` com **Keep Settings** marcado.
2. No boot seguinte:
   - `/sys/kernel/ark_caps` e `/usr/lib/ark-kernel/caps` deixam de existir automaticamente (ambos são somente-ROM e fora de `/lib/upgrade/keep.d/`).
   - `/etc/apk/repositories.d/distfeeds.list` volta ao padrão oficial de `downloads.openwrt.org`.
   - O ARK Router `v2.2.41` detecta automaticamente `perfil=stock` e retorna à Opção A padrão sem nenhum resíduo.
3. Reinstale `luci-app-ark-router-full` (se a imagem stock pura não o incluir) e confira `/usr/sbin/ark-doctor`.
