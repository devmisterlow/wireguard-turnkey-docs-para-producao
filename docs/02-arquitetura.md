# 02 — Arquitetura da Solução

## Topologia lógica

A arquitetura adota **interface única `wg0`** com divisão lógica da sub-rede `VPN_SUBNET` (`/24`) em **dois sub-blocos `/25` disjuntos**, mantendo compatibilidade com o gerenciamento nativo do TurnKey Linux e usando apenas **uma porta UDP** no roteador de borda.

| Elemento | Placeholder | Exemplo fictício (RFC 5737 / documentação) | Papel |
|---|---|---|---|
| Servidor VPN | `wg-server.example` | `SERVER_LAN_IP` | Concentrador WireGuard, roteador e firewall `nftables` |
| Rede local | `LAN_SUBNET` | `172.30.10.0/24` | Rede interna protegida |
| Gateway da LAN | `LAN_ROUTER` | `172.30.10.1` | Roteador de saída para WAN (próximo salto L2) |
| Endpoint público | `SERVER_PUBLIC_ENDPOINT` | `203.0.113.10:51820` | Endereço UDP alcançável pelos clientes |
| Rede VPN | `VPN_SUBNET` | `10.200.0.0/24` | Sub-rede lógica da interface `wg0` |
| IP VPN do servidor | `VPN_GATEWAY` | `10.200.0.1/24` | Endereço da interface `wg0` no servidor |
| Pool Modelo 1 | `CLIENT_LAN_POOL` | `10.200.0.0/25` (`.2`–`.126`) | Clientes *Split-Tunnel* com acesso à LAN |
| Pool Modelo 2 | `CLIENT_GATEWAY_POOL` | `10.200.0.128/25` (`.129`–`.254`) | Clientes *Full-Tunnel* isolados |
| Interface VPN | `wg0` | `wg0` | Túnel Camada 3 (roteamento IP puro) |
| Transporte | `WG_PORT/udp` | `51820/udp` | Encapsulamento criptográfico externo |

> **Verificação aritmética dos blocos `/25` dentro de `10.200.0.0/24`:**
> - `10.200.0.0/25`: rede `.0`, utilizáveis `.1`–`.126`, broadcast `.127` (`.1` reservado ao `VPN_GATEWAY`).
> - `10.200.0.128/25`: rede `.128`, utilizáveis `.129`–`.254`, broadcast `.255`.
> - Sobreposição: **zero**.

## Comparação: 1 interface (`wg0` + `/25`) × 2 interfaces (`wg0` + `wg1`)

| Critério | Interface única (`wg0` + `/25`) — **Adotada** | Duas interfaces (`wg0` + `wg1`) |
|---|---|---|
| Compatibilidade TurnKey (`wireguard-addclient`) | **Alta** (nativo para `wg0`) | **Média** (exige gestão manual de `wg1`) |
| Portas UDP no roteador | **1** (`WG_PORT/udp`) | **2** (ex.: `51820/udp` e `51821/udp`) |
| Isolamento entre modelos | Regras CIDR em `INPUT`/`FORWARD` (inclusive `wg0 → wg0`) | Separação por interface (`iifname`/`oifname`) + CIDR |
| Reinício independente | Não (`restart wg-quick@wg0` reinicia ambos) | Sim (`wg-quick@wg1` não afeta `wg0`) |

Se no futuro for exigida janela de manutenção independente entre os modelos, migre o pool `CLIENT_GATEWAY` para uma segunda interface `wg1` com sub-rede `/24` própria e porta UDP dedicada.

## Protocolo de transporte: UDP × serviços TCP internos

O WireGuard utiliza **exclusivamente UDP** como protocolo de transporte ([wireguard.com/protocol](https://www.wireguard.com/protocol/)). Não existe fallback ou modo nativo sobre TCP — essa decisão evita o efeito *TCP-over-TCP meltdown* (retransmissões duplicadas e colapso de vazão).

Quando um cliente `CLIENT_LAN` acessa um serviço **TCP** na LAN (SSH `22/tcp`, HTTP `80/tcp`, HTTPS `443/tcp`, banco de dados etc.), o fluxo ocorre em camadas:

1. O aplicativo do cliente gera um pacote TCP/IP destinado ao host da `LAN_SUBNET`.
2. O kernel/app WireGuard encapsula esse pacote IP interno usando ChaCha20-Poly1305.
3. O payload criptografado é transmitido em um datagrama **UDP** para `SERVER_PUBLIC_ENDPOINT:WG_PORT`.
4. O servidor descriptografa o pacote, aplica as regras `FORWARD` (`nftables`) e entrega o pacote TCP original ao dispositivo da LAN.

## Fluxo de pacotes e Cryptokey Routing

De acordo com a documentação oficial do WireGuard (<https://www.wireguard.com/>), `AllowedIPs` cumpre **dois papéis simultâneos**:
- **Na saída (roteamento):** seleciona o peer com o prefixo mais específico correspondente ao IP de destino.
- **Na entrada (ACL / anti-spoofing):** descarta o pacote se o IP de origem do pacote IP interno não pertencer ao `AllowedIPs` daquele peer.

## Políticas de comunicação (resumo)

| Origem \ Destino | Admin do Servidor (`wg0` `INPUT`) | `LAN_SUBNET` / RFC1918 | Peers `CLIENT_LAN` | Peers `CLIENT_GATEWAY` | Internet Pública |
|---|---|---|---|---|---|
| **`CLIENT_LAN`** | Portas autorizadas | **Permitido** | **Permitido** | **Bloqueado** | Fora do túnel |
| **`CLIENT_GATEWAY`** | **Bloqueado** | **Bloqueado** | **Bloqueado** | **Bloqueado** | **Permitido (NAT)** |

Veja os diagramas completos em [`diagrams/architecture/vpn-architecture.puml`](../diagrams/architecture/vpn-architecture.puml).

## Referências oficiais

- WireGuard Protocol & Cryptography: <https://www.wireguard.com/protocol/>
- WireGuard Quick Start: <https://www.wireguard.com/quickstart/>
- Debian Wiki — WireGuard: <https://wiki.debian.org/WireGuard>
