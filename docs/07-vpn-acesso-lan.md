# 07 — Modelo 1: VPN com Acesso à Rede Local (`CLIENT_LAN`)

## Finalidade

Permitir que dispositivos remotos acessem:
- O servidor WireGuard (`VPN_GATEWAY`) nos serviços explicitamente autorizados.
- Dispositivos e serviços TCP/UDP da rede local (`LAN_SUBNET`).
- Demais peers do pool `CLIENT_LAN` (`10.200.0.0/25`).

**Sem** encaminhar a navegação geral de Internet do cliente pelo servidor (*Split-Tunnel*).
**Sem** permitir acesso aos peers `CLIENT_GATEWAY` (`10.200.0.128/25`).

## Alocação de endereços (fictícia / documentação)

- Pool `CLIENT_LAN`: `10.200.0.0/25` (`.1` servidor, `.2`–`.126` clientes).
- Peer no servidor: `AllowedIPs = 10.200.0.2/32` (um `/32` único por cliente).
- Arquivo de exemplo sanitizado: [`configs/examples/client-lan.conf.example`](../configs/examples/client-lan.conf.example).

## Por que `AllowedIPs` do cliente usa `/25` e não `/24`

No perfil `CLIENT_LAN`:
```ini
AllowedIPs = 172.30.10.0/24, 10.200.0.0/25
```
1. Não inclui `0.0.0.0/0` → tráfego de Internet sai pela conexão original do cliente.
2. Inclui `172.30.10.0/24` (`LAN_SUBNET`) → somente a rede local autorizada entra no túnel.
3. Inclui `10.200.0.0/25` em vez de `10.200.0.0/24` → o cliente sequer tenta enviar pacotes ao pool `CLIENT_GATEWAY` (`10.200.0.128/25`), complementando o bloqueio bidirecional do `nftables` (*defense-in-depth*).

## Cadastro com ferramenta nativa do TurnKey (quando aplicável)

No **[SERVIDOR]**, confirme primeiro os IPs já usados em `wg0.conf` para garantir que o novo cliente caia em `CLIENT_LAN_POOL` (`10.200.0.2`–`.126`). Se o `wireguard-addclient` alocar sequencialmente a partir de `.2`, ele respeita o bloco automaticamente até 125 clientes LAN:

```bash
wireguard-addclient <nome-cliente-lan> <LAN_SUBNET>
```
- **Atenção:** revise o arquivo gerado em `/etc/wireguard/clients/<nome-cliente-lan>.conf` **sem** exibir a `PrivateKey`, conferindo se `AllowedIPs` contém `<LAN_SUBNET>, <CLIENT_LAN_POOL>` (e **não** `0.0.0.0/0` nem `CLIENT_GATEWAY_POOL`).
- Se o `wireguard-addclient` gerar `AllowedIPs` mais amplo do que o desejado, ajuste manualmente o arquivo do cliente **e** confirme `AllowedIPs = <IP_UNICO>/32` no `[Peer]` do servidor.

## Rota de retorno entre `LAN_SUBNET` e `CLIENT_LAN`

Para que hosts da LAN respondam (e iniciem conexões bidirecionais) para `CLIENT_LAN`, há duas abordagens:

| Abordagem | Prós | Contras |
|---|---|---|
| **A — Rota estática no `LAN_ROUTER`** (`10.200.0.0/24 via SERVER_LAN_IP`) *(recomendada)* | Hosts da LAN veem o IP real do cliente VPN; permite tráfego bidirecional iniciado pela LAN. | Requer acesso administrativo ao roteador da LAN. |
| **B — NAT (`masquerade`) em `<LAN_IF>` para `CLIENT_LAN → LAN_SUBNET`** | Funciona sem alterar o roteador. | Hosts da LAN veem apenas `SERVER_LAN_IP`; impede conexões iniciadas da LAN para um peer VPN. |

## DNS no `CLIENT_LAN`

- Por padrão no *Split-Tunnel*, o DNS público continua sendo o da conexão local do cliente.
- Se for necessário resolver nomes internos da LAN, configure `DNS = <LAN_INTERNAL_DNS>` com cuidado (em alguns sistemas Android/Linux, definir `DNS` em um perfil *Split-Tunnel* faz **todas** as consultas DNS passarem pelo servidor configurado — valide com `dig`/`nslookup` na Fase 5).

## Peer-to-peer (`CLIENT_LAN` ↔ `CLIENT_LAN`)

Como todos os peers compartilham `wg0`, pacotes entre `CLIENT_LAN_01` e `CLIENT_LAN_02` entram por `wg0`, passam pela decisão de roteamento do kernel, atravessam a chain `FORWARD` (`iifname "wg0" oifname "wg0"`) e retornam por `wg0` criptografados para o peer destino. Por isso a regra `nftables` libera `wg0 → wg0` **somente** quando origem **e** destino pertencem a `10.200.0.0/25`.
