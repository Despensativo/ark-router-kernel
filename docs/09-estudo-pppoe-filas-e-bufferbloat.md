# 09 — Estudo Técnico: Por que o PPPoE (e Outros Protocolos) Gargalam Roteadores, Causam Bufferbloat e Como a Fila Disciplinada Resolve

Este estudo responde, com base em arquitetura real de redes de provedores (ISP/BNG/GPON), hardware de placas de rede (NIC/RSS) e datapath do kernel Linux `6.12`, quatro perguntas que quase todo usuário avançado faz:

1. **Por que os provedores ainda usam PPPoE em fibra óptica de 1 Gbps+? É "maldade"?**
2. **Por que o PPPoE cria um gargalo brutal que trava velocidade ou explode o ping mesmo em roteadores quad-core modernos?**
3. **Outros protocolos (IPoE/DHCP, DOCSIS, VLAN, WireGuard, Wi-Fi) sofrem do mesmo mal?**
4. **Quais usos reais são mais atingidos e qual é a melhor arquitetura de fila para cada cenário?**

---

## 1. Por que os Provedores Ainda Usam PPPoE em 2026? (Não é Maldade — É Economia Operacional)

O PPPoE (*Point-to-Point Protocol over Ethernet*, RFC 2516, criado em 1999 para a era ADSL) ainda domina grande parte das redes FTTH/GPON no Brasil, Europa (Alemanha, Espanha, Portugal, Reino Unido) e Ásia. O motivo **não é sabotagem contra gamers nem economia de banda** — é **gestão de assinantes em escala**:

| Necessidade do Provedor (ISP) | Como o PPPoE resolve barato e universalmente | O que exige migrar para IPoE (DHCP puro) |
| :--- | :--- | :--- |
| **Autenticação e Planos** | Usuário/senha validados no **RADIUS/AAA** do BNG. Trocar de 500M para 1G ou suspender por inadimplência acontece em 1 segundo via **CoA** (*Change of Authorization*). | Exige identificar o cliente pela porta física da OLT (**DHCP Option 82** / Circuit-ID) ou **DHCP Option 60/61** + integração profunda entre OLT, switch de agregação e BNG. |
| **Conformidade Legal (Logs & CGNAT)** | Cada sessão PPPoE tem início, fim, IPv4/CGNAT e prefixo IPv6-PD registrados atomicamente em *RADIUS Accounting* (obrigatório por leis como o Marco Civil da Internet). | Precisa correlacionar leases DHCPv4 + DHCPv6-PD + porta PON + tabela de NAT no CGNAT sem perder rastreabilidade em quedas de energia. |
| **Controle de Sessão e Isolamento L2** | Túnel ponto-a-ponto direto entre o roteador do cliente e o BNG — imune a broadcast/ARP spoofing entre vizinhos e compatível com qualquer roteador do mercado. | Exige L2 hardening rigoroso (DAI, IP Source Guard, DHCP Snooping) em todas as OLTs e switches de acesso. |
| **Custo de Migração** | Base legada de centenas de milhares (ou milhões) de ONTs/roteadores já provisionados. | Custo alto de licenças BNG IPoE, reengenharia de OLTs multi-fabricante e risco de derrubar clientes em produção. |

**Resumo honesto:** o provedor usa PPPoE porque ele simplifica o lado da operadora (faturamento, bloqueio, suporte e auditoria). O efeito colateral — que o provedor raramente mede — cai inteiro nas costas da CPU do roteador doméstico.

---

## 2. A Física do Gargalo PPPoE: Por que Até Roteadores Potentes Travam na Fila

Quando você assina 600 Mbps, 800 Mbps ou 1 Gbps em PPPoE e ativa controle de latência (SQM), **quatro gargalos se empilham no caminho de cada pacote**:

```mermaid
flowchart TD
    ISP["Fibra GPON / BNG<br/>(Policer FIFO gigante → causa bufferbloat sem SQM)"] --> NIC["NIC WAN do Roteador<br/>Quadro EtherType 0x8864 (PPPoE +8 B / VLAN +4 B)"]
    NIC --> RSS["1) Colapso de RSS em Hardware<br/>NIC não lê IP/TCP atrás de 0x8864<br/>→ 100% do tráfego cai na Fila RX 0 (1 único núcleo!)"]
    RSS --> LOCK["2) Trava Única do qdisc (CAKE Stock)<br/>ifb4pppoe-wan tem 1 única fila/lock<br/>→ 4 núcleos disputam o mesmo lock (~500–650 Mbps teto)"]
    LOCK --> SFO["3) Conflito com Offload no OpenWrt Stock<br/>HW PPE pula o SQM (nota D/F) | SFO Stock burla ifb4*"]
    SFO --> WIFI["4) Segundo Gargalo Oculto: Fila Wi-Fi<br/>AQL alto + tx_burst + MU-EDCA 2,04 s + DSCP sujo"]
```

### Gargalo 1 — Colapso de RSS (Receive Side Scaling) em 1 Núcleo
Placas de rede modernas usam **RSS em hardware** (hash Toeplitz sobre `IP origem + IP destino + porta TCP/UDP`) para espalhar pacotes entre os 4 ou 8 núcleos da CPU.
- Em **IPoE/Ethernet padrão** (`EtherType 0x0800` IPv4 ou `0x86DD` IPv6), o chip lê os cabeçalhos IP/TCP diretamente e balanceia as filas RX em hardware.
- Em **PPPoE** (`EtherType 0x8864`), existem **8 bytes extras** (6 B PPPoE + 2 B PPP) — e muitas vezes **+4 B de VLAN 802.1Q** — *antes* do cabeçalho IP. A maioria dos SoCs embarcados (MediaTek Filogic, Qualcomm, Broadcom e muitas NICs antigas) não consegue fazer parse interno atrás de `0x8864`. Como MAC e `Session ID` são constantes para 100% dos pacotes da casa, **todo o download deságua na Fila RX 0 → 1 única interrupção (IRQ) → 1 único núcleo de CPU**.

### Gargalo 2 — Overhead de Encapsulamento, MTU `1492` e Mais Pacotes por Segundo (PPS)
- Sem RFC 4638 (*Baby Jumbo* `MTU 1500` sobre `1508`), o PPPoE reduz a carga útil de `1500` para `1492` bytes, gerando mais pacotes por segundo para a mesma banda e exigindo MSS clamping + desencapsulamento `pppoe_rcv()` pacote a pacote.

### Gargalo 3 — A Trava Única do Shaper (`qdisc_lock`) no SQM Tradicional
- Sem SQM, a fila se forma **no equipamento da operadora (BNG/OLT)** — que usa buffers FIFO gigantes (*tail-drop*). Quando você baixa um jogo ou faz backup, essa fila enche e retém pacotes pequenos por **60 ms a 300 ms** (**bufferbloat**).
- Para controlar a latência, o roteador precisa **tomar posse do gargalo**, criando uma fila disciplinada (AQM + Fair Queuing, como **CAKE** ou **fq_codel**) ligeiramente abaixo da velocidade real da operadora.
- **O problema no kernel Stock:** o CAKE tradicional (`cake` single-queue) no `ifb4pppoe-wan` possui **uma única trava de fila (`qdisc_lock`)**. Mesmo espalhando pacotes em software via RPS, todos os núcleos ficam esperando na porta da mesma fila. Em um ARM quad-core Cortex-A53 (`MT7986A`, como Acer W6x ou GL-MT6000 Flint 2), a CPU satura entre **500 e 650 Mbps** — e **quando a CPU do roteador chega a 98–100%, o próprio roteador vira a fonte de bufferbloat e trava o throughput**.

### Gargalo 4 — O Dilema Clássico do Offload
- **Hardware Flow Offload (PPE/HWNAT):** atinge 1–2,5 Gbps com 2% de CPU, **mas contorna totalmente o Linux TC/SQM** — resultado: velocidade máxima no Speedtest, mas latência sob carga degradada (nota C/D/F).
- **Software Flow Offload (SFO) no OpenWrt Stock:** no hook `ingress` da WAN, o flowtable captura o pacote *antes* ou contornando o `ifb4*`, anulando o shaping de download do SQM.

---

## 3. E os Outros Protocolos? Eles Também Sofrem?

**Sim.** Trocar PPPoE por IPoE alivia o custo de CPU na recepção, **mas NÃO elimina o bufferbloat nem a necessidade de fila disciplinada**:

| Tecnologia / Protocolo | Gargalo de CPU / RSS | Problema de Fila / Bufferbloat | Onde o ARK ajuda |
| :--- | :--- | :--- | :--- |
| **Fibra PPPoE (+ VLAN)** | **Crítico** (colapso RSS `0x8864` + encapsulamento) | Policer/shaper FIFO no BNG/OLT da operadora | **Ganho máximo:** `cake_mq` + SFO pós-`ifb` + `direct_xmit` + `625` PPPoE RCU + `dsa_gro=1`. |
| **Fibra IPoE / DHCP puro** | Médio (RSS funciona em hardware, mas `cake` single-queue ainda trava 1 núcleo acima de ~700M–1G) | Mesmo policer FIFO na OLT/BNG (ex.: plano 1G em GPON 2.5G explode latência sob carga) | `cake_mq` multi-núcleo + SFO pós-`ifb` sustentam **1–2 Gbps+** com nota **A+**. |
| **Cabo Coaxial (DOCSIS)** | Baixo/Médio | **Extremo** — upload assimétrico apertado, agendamento MAC *grant-request* e filas enormes no CMTS/modem (spikes de 30–200 ms) | CAKE (`docsis` overhead + `dual-srchost`/`dual-dsthost`) elimina o bufferbloat do upload e estabiliza chamadas/jogos. |
| **VPN (WireGuard / OpenVPN)** | **Alto** — túnel UDP é 1 única tupla `IP:porta` (mesmo colapso de RSS do PPPoE) + criptografia | Encapsulamento + MTU menor (`1280–1420`) | Guardas automáticos do ARK evitam regressões de offload em túnel e preservam shaping estável. |
| **Wi-Fi 5/6/7 (O Gargalo Oculto)** | IRQ do rádio (`mt7915e`) concentrada em 1 núcleo | Filas internas do driver (`AQL` alto, `tx_burst`, `MU-EDCA` de `2,04 s` e marcações DSCP falsas da WAN inflando `AC_VI`/`AC_VO`) | **Userspace ARK `v2.2.42`:** `ark_egress_wash` + `tx_burst=0` + `cwmin=31` + `MU-EDCA 8 ms` + `AQL proporcional` → **A+ 5/5 verde até no Wi-Fi 5 GHz** (`-11 ms` no p95!). |

---

## 4. Quais Setores e Usos Reais Mais Sofrem Sem Fila Disciplinada?

Qualquer aplicação **interativa em tempo real** envia pacotes pequenos e frequentes que precisam cruzar o roteador em poucos milissegundos — e sofre imediatamente quando um fluxo pesado (download de jogo, backup em nuvem, streaming 4K, torrent) enche uma fila FIFO:

- **Jogos Competitivos Online** (*CS2, Valorant, LoL, Warzone, Apex, EA FC*): pacotes de 60–150 bytes a cada 8–16 ms. Um pico de 40 ms ou jitter de 15 ms causa perda de registro de tiro (*hit-reg*), *peeker's advantage* invertido, *rubber-banding* e desconexão.
- **Live Streaming (Twitch, YouTube, Kick)**: upload precisa de taxa contínua e previsível; sem Fair Queuing + AQM no upload, um único backup de celular (iCloud/Google Photos) causa *dropped frames* imediatos no OBS.
- **Trabalho Remoto, Videochamadas, VoIP e Telemedicina** (*Teams, Zoom, Meet, Discord, SIP*): áudio robótico, congelamento de câmera e atraso de fala aparecem assim que o ping sob carga passa de `+30 ms`.
- **Ambientes Multi-Usuário / Famílias / Escritórios**: 1 dispositivo baixando atualização na Steam/PS5/Xbox em 800 Mbps derruba navegação, IPTV e reuniões de todos os outros dispositivos sem isolamento por host (`dual-dsthost` / `dual-srchost`).
- **Trading, Acesso Remoto (SSH, Parsec, Moonlight, RDP)**: qualquer fila retida transforma digitação e controle remoto em resposta "elástica" inutilizável.

---

## 5. Como a Arquitetura ARK Quebra o Gargalo (Mantendo a Fila Disciplinada)

<p align="center">
  <img src="assets/ark-kernel-datapath.jpg" alt="PPPoE + SQM Datapath: OpenWrt Stock vs ARK Kernel ark2" width="100%">
</p>

Em vez de escolher entre **"velocidade alta com lag (Hardware Offload)"** ou **"latência boa mas travado em 550 Mbps (SQM Stock)"**, o ecossistema **ARK Router Kernel (`25.12.6-ark2`) + `luci-app-ark-router` (`v2.2.42+`)** ataca todos os gargalos em conjunto:

1. **Quebra da trava única do shaper (`701-03..07` — `cake_mq` multi-núcleo em `ifb4*`):** divide o shaping CAKE em múltiplas filas independentes (4 em quad-core, 2 em dual-core) distribuídas entre os núcleos da CPU.
2. **SFO Pós-`ifb` (`999-714..717` + `703-01/02`):** **100% dos pacotes de download passam primeiro pelo shaper (`ifb4*`)** — garantindo AQM, Fair Queuing e controle de taxa — e **somente depois** entram no fast-path do `flowtable` (**99,78% de offload após o CAKE, 0% de bypass**).
3. **Entrega direta sem segunda fila (`ifb.direct_xmit=1`) + `dsa_gro=1` + `rx_dim_max_us=0` (Filogic):** elimina re-enfileiramento desnecessário e agrega quadros do switch DSA em uma única passada NAPI (**-81% de softirqs `NET_RX` no Core 3** e **-51% no total** em 800/720 Mbps no W6x).
4. **Higiene completa da fila Wi-Fi (100% universal no `v2.2.42`):** `ark_egress_wash` remove DSCPs espúrios vindos da WAN, enquanto `tx_burst=0`, `tx_queue_data2_cwmin=31`, `he_mu_edca_*_timer=1` (`8 ms`) e `aql_threshold` proporcional (`3000 µs` em 5 GHz) mantêm o Wi-Fi livre de spikes sob carga.

---

## 6. Guia Prático: Qual Solução Escolher para o Seu Cenário?

| Seu Cenário Real | Melhor Solução Recomendada | Por quê |
| :--- | :--- | :--- |
| **Internet até ~450–500 Mbps** (Fibra, DOCSIS, Starlink) | **OpenWrt Stock + `luci-app-ark-router v2.2.42` (CAKE)** | CPU de roteadores modernos já dá conta com folga em Stock; você ganha todas as otimizações universais de Wi-Fi A+ sem precisar trocar de kernel. |
| **Fibra PPPoE ou IPoE de 500 Mbps a 2 Gbps+ (Jogos + Wi-Fi + Família)** | **ARK Router Kernel (`25.12.6-ark2`) + `CAKE (cake_mq)` + SFO pós-`ifb`** *(padrão recomendado)* | Menor uso de CPU (~168% vs ~216% no quad-core em 800/690 Mbps), menor ping sequencial, isolamento justo por dispositivo (`dual-dsthost`/`dual-srchost`) + A+ 5/5 verde no cabo e no Wi-Fi. |
| **Carga Bidirecional Pesada Simultânea + Prioridade Estrita por Classe/Porta Gaming** | **ARK Router Kernel (`25.12.6-ark2`) + `ARK HFSC + fq_codel` + SFO pós-`ifb`** | `fq_codel` também se beneficia integralmente do `ark2` (SFO pós-`ifb`, `direct_xmit=1`, `dsa_gro=1`); em benchmark simultâneo `800/690 Mbps`, entregou maior throughput combinado (`698,5 / 568,2 Mbps`, `RPM 1688`, max core `64%`). |
| **Roteador Secundário / AP Satélite (ex.: Cudy WR3000 16 MB)** | **OpenWrt Stock + `luci-app-ark-router-ap v2.2.42`** | APs não fazem NAT/PPPoE/SQM WAN; o pacote `-ap` já aplica `tx_burst=0`, `cwmin=31`, `MU-EDCA 8 ms` e `AQL proporcional` mantendo o `/overlay` leve. |
| **Outro Hardware (`x86_64`, NanoPi, RPi, Qualcomm, W6x `-ubootmod`)** | **Compilar `ARK Router Kernel` (`generic-only` ou `target-filogic`)** | Siga [`08-portar-outros-dispositivos.md`](08-portar-outros-dispositivos.md) ou forneça [`AGENTS.md`](../AGENTS.md) ao seu assistente de IA para replicar a receita com segurança. |
