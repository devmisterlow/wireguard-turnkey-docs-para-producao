# 08 — Modelo 2: VPN em Modo Gateway de Saída (`CLIENT_GATEWAY`)

## Finalidade

Encaminhar **todo o tráfego IPv4** do cliente (`0.0.0.0/0`) pelo servidor WireGuard (`wg-server.example`), utilizando NAT (*Masquerading*) na interface de saída `<WAN_IF>`, com **isolamento absoluto** da infraestrutura interna.

## O que o `CLIENT_GATEWAY` PODE e NÃO PODE fazer

- **PODE:** enviar e receber tráfego para IPs públicos da Internet (incluindo DNS público externo `1.1.1.1`, `9.9.9.9` ou outro aprovado), saindo com o IP público da rede do servidor.
- **NÃO PODE:**
  - Acessar `LAN_SUBNET` (dispositivos, servidores, impressoras ou painel do `LAN_ROUTER`).
  - Acessar qualquer faixa privada/reservada/RFC1918/Docker/CGNAT/link-local (`10.0.0.0/8`, `100.64.0.0/10`, `127.0.0.0/8`, `169.254.0.0/16`, `172.16.0.0/12`, `192.168.0.0/16`, `224.0.0.0/4`, `240.0.0.0/4`).
  - Acessar **outros peers VPN** (`CLIENT_LAN` ou outros `CLIENT_GATEWAY`) — e vice-versa (isolamento bidirecional).
  - Acessar **serviços administrativos ou internos do servidor** pelo túnel (`INPUT` em `wg0`: SSH `22`, HTTP `80`, HTTPS `443`, Webmin `12321`, DNS `53`, ICMP).

## Por que bloquear `192.168.0.0/16` / `LAN_SUBNET` NÃO quebra a Internet

Quando o servidor `wg-server.example` está atrás de um roteador `LAN_ROUTER` (ex.: `172.30.10.1`), um pacote destinado a `1.1.1.1` usa `LAN_ROUTER` apenas como próximo salto de **Camada 2 (endereço MAC)**. O IP de destino de **Camada 3** (`ip daddr`) continua sendo `1.1.1.1` (público). Assim, `ip daddr @internal_ipv4 counter drop` bloqueia acessos reais à LAN e à interface web do roteador sem impedir o roteamento de pacotes destinados à Internet pública.

## Por que bloquear `INPUT` em `wg0` NÃO quebra o handshake

O tráfego WireGuard externo criptografado (`WG_PORT/udp`) chega pela interface física (`<WAN_IF>`), **não** pela interface virtual `wg0`. O bloqueio `iifname "wg0" ip saddr 10.200.0.128/25 counter drop` na chain `INPUT` atua somente sobre pacotes **já descriptografados** destinados ao próprio servidor (como tentar `ssh VPN_GATEWAY` pelo túnel).

## Avaliação técnica de DNS (prevenção de vazamento e acesso interno)

| Opção de DNS no perfil | Resultado | Recomendação |
|---|---|---|
| DNS interno da LAN (`<LAN_ROUTER>`) | **Quebra** (bloqueado por `@internal_ipv4`) ou cria caminho para DNS interno | **Não usar** |
| DNS no próprio servidor (`VPN_GATEWAY`) | **Quebra** (bloqueado na chain `INPUT`) e aumenta superfície de ataque | **Não usar** |
| Sem `DNS =` no perfil | Risco de *DNS leak* usando o DNS da operadora/Wi-Fi fora do túnel | **Não usar** |
| **DNS público externo** (`DNS = 1.1.1.1, 9.9.9.9`) | Trafega criptografado pelo túnel (`0.0.0.0/0` + NAT WAN), sem expor DNS interno | **Recomendado** |

## Avaliação técnica de IPv6 (prevenção de vazamento *dual-stack*)

Em clientes conectados a redes Wi-Fi ou móveis com IPv6 ativo, configurar apenas `AllowedIPs = 0.0.0.0/0` permite que pacotes IPv6 **saiam fora do túnel** (*IPv6 leak*). Existem três cenários:

1. **Servidor SEM saída IPv6 pública (mais comum em LAN residencial/escritório):**
   - Teste no cliente `AllowedIPs = 0.0.0.0/0, ::/0` mantendo `iifname "wg0" meta nfproto ipv6 counter drop` no servidor (`INPUT` e `FORWARD`).
   - **Atenção:** este comportamento depende da pilha de rede do cliente (Android/Linux). **Sempre valide em teste real** se o navegador e apps fazem fallback rápido para IPv4 sem travar nem vazar IPv6. Não presuma antes de testar.
2. **Servidor COM saída IPv6 pública:**
   - Habilite sub-rede ULA interna (ex.: `fd00:200::/64`), `net.ipv6.conf.all.forwarding = 1`, `ip6` `masquerade` (ou prefix delegation) e replique **todas** as regras de isolamento em IPv6 (`ip6 daddr @internal_ipv6 drop` e bloqueio de `INPUT`/peers).
3. **Cliente sem suporte a `::/0`:**
   - Documente formalmente a limitação e informe o operador que redes *dual-stack* exigem desabilitação ou firewall IPv6 no próprio dispositivo cliente.

## Alocação de endereço no pool dedicado

Use sempre um IP dentro de `CLIENT_GATEWAY_POOL` (`10.200.0.128/25`, ex.: `10.200.0.129/32`) — **não** deixe o script automático alocar dentro do bloco `CLIENT_LAN_POOL` (`.2`–`.126`), pois a separação por `/25` é a base das regras `nftables`.

Arquivo de exemplo sanitizado: [`configs/examples/client-gateway.conf.example`](../configs/examples/client-gateway.conf.example).
