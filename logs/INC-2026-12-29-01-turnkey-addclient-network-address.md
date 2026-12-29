# INC-2026-12-29-01 — Endereço `.0/32`, `AllowedIPs` com espaço, `DNS` duplicado e MTU `1820` no TurnKey WireGuard 19.1.1

> **Nota de sanitização:** chaves, senhas e endereços IP reais foram omitidos ou substituídos por placeholders.

## Metadados

| Campo | Valor |
|---|---|
| **ID** | `INC-2026-12-29-01` |
| **Data** | `2026-12-29` |
| **Componente** | `turnkey-wireguard-19.1.1-trixie-amd64` (`Debian 13.8`, kernel `6.12`, `iptables v1.8.11 legacy`) |
| **Severidade** | `Alta` |
| **Status** | `Corrigido no servidor — aguardando teste end-to-end no dispositivo cliente` |

## 1. Sintomas identificados na auditoria

1. Um peer exibia `allowed ips: <VPN_NETWORK>/32` (endereço de rede `.0/32`) em `wg show`, dando a impressão de erro de prefixo `/32` no servidor (embora `wg0` em si já estivesse com `<VPN_GATEWAY>/24` e rota conectada `proto kernel`).
2. No arquivo do cliente gerado pelo TurnKey, `Address` não possuía máscara (`/32`) e `AllowedIPs` separava sub-redes por **espaço** em vez de **vírgula**.
3. `wg0.conf` continha a diretiva `DNS = <LAN_ROUTER>` repetida **4 vezes**.
4. A interface física possuía `MTU 1900`, fazendo o WireGuard assumir `MTU 1820` (alto demais para caminhos padrão de Internet `1500` / PPPoE `1492`).
5. O firewall padrão usava `iptables legacy` com políticas `ACCEPT` e `FORWARD -i wg0 -j ACCEPT` + `MASQUERADE` global (sem isolamento entre clientes, LAN e administração do servidor).
6. Um par de chaves extra do servidor (criado posteriormente) não correspondia à interface `wg0` ativa (`server.pub` correspondia ao `wg0` vivo).

## 2. Causa raiz comprovada

Inspeção do utilitário nativo `/usr/local/bin/wireguard-addclient` do TurnKey Linux `19.1.1`:
- `get_next_ip()` usa `itertools.product('01', repeat=right_part_size)` iniciando em `00000000` (`.0` — o **endereço de rede**!), alocando `<VPN_NETWORK>/32` ao primeiro cliente.
- A linha `Address = {client_virt_ip}` omite o sufixo `/32`.
- A linha `AllowedIPs = {allowed_ips}` grava exatamente o texto informado (separado por espaço quando o operador digita sem vírgula).
- Chamadas `wg-quick save wg0` (e `SaveConfig = true` em versão anterior) duplicam diretivas `DNS =` existentes.
- `iptables v1.8.11 (legacy)` é o backend instalado por padrão (`nftables` não vem instalado).

## 3. Correção aplicada no servidor

1. Backup completo com `SHA256SUMS` verificado (`12/12 OK`) em diretório protegido (`chmod 700`).
2. Criação de `/etc/wireguard/wg0-firewall.sh` (`chmod 700`), idempotente via `PostUp`/`PostDown`, com chains dedicadas `WG_INPUT`, `WG_FORWARD`, `WG_NAT`, `WG6_INPUT` e `WG6_FORWARD` (isolamento bidirecional completo de `CLIENT_GATEWAY`).
3. Reconfiguração limpa de `/etc/wireguard/wg0.conf` (`Address = <VPN_GATEWAY>/24`, `MTU = 1420`, `SaveConfig = false`, sem `DNS =` duplicado no servidor).
4. Correção do peer `CLIENT_LAN` para `<CLIENT_LAN_01>/32`, `MTU = 1420`, `AllowedIPs = <LAN_SUBNET>, <CLIENT_LAN_POOL>` e `PersistentKeepalive = 25`.
5. Criação de `CLIENT_GATEWAY` com par de chaves exclusivo em `<CLIENT_GATEWAY_01>/32`, `MTU = 1420`, `DNS = 1.1.1.1, 9.9.9.9`, `AllowedIPs = 0.0.0.0/0, ::/0` e `PersistentKeepalive = 25`.
6. Permissões reforçadas (`700` diretórios, `600` arquivos `.conf`/`.key`/`clients.json`).

## 4. Validação realizada

- `validate-config.sh`: `wg0.conf` (`server`), `CLIENT_LAN` (`client-lan`) e `CLIENT_GATEWAY` (`client-gateway`) → **APROVADO (0 avisos)**.
- `systemctl restart wg-quick@wg0`: `active`, `enabled`, `inet <VPN_GATEWAY>/24`, `mtu 1420`, rota `proto kernel`, zero regras antigas amplas, contagens de jumps idempotentes (`WG_INPUT=1`, `WG_FORWARD=2`, `WG_NAT=1`, `WG6_INPUT=1`, `WG6_FORWARD=2`), `net.ipv4.ip_forward = 1`.
- **Pendente:** teste end-to-end com cliente real (handshake, LAN, TCP interno, saída pública, isolamento negativo `FW-01..09`, DNS/IPv6).

## 5. Ação preventiva

- Não utilizar `wireguard-addclient` sem revisar manualmente o IP alocado (evitar `.0`), o `/32` de `Address`, a vírgula em `AllowedIPs` e manter `SaveConfig = false`.
- Definir IP LAN estático ou reserva DHCP no `LAN_ROUTER` para que o *port-forward* UDP `WG_PORT` permaneça válido.
