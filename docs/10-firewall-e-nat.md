# 10 — Firewall, Forwarding e NAT (`nftables`)

## Por que `nftables`

No Debian moderno (incluindo Debian 12/13), `nftables` é o framework nativo do kernel Linux para filtragem e NAT, substituindo `iptables` legado ([wiki.debian.org/nftables](https://wiki.debian.org/nftables)).

Consulte o arquivo completo comentado em [`configs/examples/nftables-wg-policy.conf.example`](../configs/examples/nftables-wg-policy.conf.example).

## Regra de ouro antes de aplicar em um servidor existente

> Em `nftables`, **todas** as chains registradas no mesmo hook são avaliadas por prioridade. Um `accept` em `table inet wg_policy` **não** anula um `drop` em outra tabela (ex.: firewall gerenciado pelo Webmin ou `iptables-nft`).

Antes de ativar, execute no **[SERVIDOR]**:
```bash
nft list ruleset && iptables -S 2>/dev/null; iptables -t nat -S 2>/dev/null
```
- Se já houver política ativa, **integre** as regras à tabela existente ou valide a interação em janela controlada com acesso de console local disponível.
- **Nunca** execute `nft flush ruleset` remotamente sem plano de reversão (risco de perder acesso SSH).

## Ordem lógica das regras na chain `forward`

1. `ct state invalid counter drop` — descarta pacotes malformados/fora de estado.
2. `ct state established,related accept` — permite retorno automático de conexões já autorizadas.
3. **Bloqueios explícitos de isolamento do `CLIENT_GATEWAY` (ANTES de qualquer `accept`):**
   - `iifname "wg0" ip saddr 10.200.0.128/25 oifname "wg0" counter drop` (bloqueia gateway → qualquer peer VPN).
   - `iifname "wg0" oifname "wg0" ip daddr 10.200.0.128/25 counter drop` (bloqueia qualquer peer VPN → gateway).
   - `iifname "wg0" ip saddr 10.200.0.128/25 ip daddr @internal_ipv4 counter drop` (bloqueia LAN, RFC1918, Docker, CGNAT, link-local, loopback e multicast).
   - `iifname "wg0" meta nfproto ipv6 counter drop` (bloqueia encaminhamento IPv6 enquanto não homologado).
4. **Saída autorizada do `CLIENT_GATEWAY`:**
   - `iifname "wg0" ip saddr 10.200.0.128/25 oifname "<WAN_IF>" counter accept`.
5. **Regras autorizadas do `CLIENT_LAN`:**
   - `wg0` (`CLIENT_LAN_POOL`) → `wg0` (`CLIENT_LAN_POOL`).
   - `wg0` (`CLIENT_LAN_POOL`) → `<LAN_IF>` (`LAN_SUBNET`).
   - `<LAN_IF>` (`LAN_SUBNET`) → `wg0` (`CLIENT_LAN_POOL`), quando bidirecional com rota estática.
6. **Política padrão:** `policy drop`.

## Atenção: contadores (`counter`) para auditoria

Adicionar `counter` nas regras críticas permite comprovar objetivamente durante os testes se pacotes proibidos (ex.: `CLIENT_GATEWAY` tentando acessar `LAN_SUBNET` ou SSH do servidor) realmente foram **descartados** pela regra esperada:

```bash
nft list table inet wg_policy
```

## Validação de sintaxe antes de aplicar (dry-run) — **[SERVIDOR]**

```bash
nft -c -f /etc/nftables.d/wg-policy.nft
```
- **O que faz:** testa a sintaxe e consistência do arquivo (`-c`, *check*) **sem** alterar o firewall em execução.
- **Por que:** evita derrubar o firewall ou perder SSH por erro de digitação.
- **Resultado esperado:** saída vazia e código de retorno `0`.
- **Erros possíveis:** nome de interface inválido, faixa CIDR malformada ou erro de chaves `{ }`.
- **Desfazer:** não se aplica (somente validação).

## Aplicação e rollback seguro — **[SERVIDOR]**

- **Aplicar:** `nft -f /etc/nftables.d/wg-policy.nft` (para persistir no boot, inclua `include "/etc/nftables.d/wg-policy.nft"` em `/etc/nftables.conf` e execute `systemctl enable --now nftables`, validando antes com `nft -c -f /etc/nftables.conf`).
- **Rollback imediato:** `nft delete table inet wg_policy` (remove apenas a tabela adicionada, preservando outras tabelas).

## Alternativa nativa TurnKey Linux `19.1.1`: `iptables v1.8.11 (legacy)`

Na auditoria real do appliance `turnkey-wireguard-19.1.1-trixie-amd64`, verificou-se que o backend instalado por padrão é **`iptables legacy`** (`nftables` não vem instalado). Para preservar as ferramentas nativas da distribuição sem instalar pacotes extras, utilize o script idempotente sanitizado [`configs/examples/wg0-firewall-iptables.sh.example`](../configs/examples/wg0-firewall-iptables.sh.example) acionado por `PostUp` e `PostDown` em `wg0.conf`:

- `WG_INPUT`: libera `WG_PORT/udp` apenas na interface física; bloqueia 100% do `CLIENT_GATEWAY_POOL` no acesso interno ao servidor.
- `WG_FORWARD`: aplica isolamento bidirecional `wg0 ↔ wg0` para `CLIENT_GATEWAY`, bloqueia RFC1918/LAN/Docker/link-local/CGNAT/multicast e permite saída somente para Internet pública.
- `WG_NAT`: `MASQUERADE` para saída Internet do `CLIENT_GATEWAY` (e opcionalmente para `CLIENT_LAN` enquanto não houver rota estática no roteador LAN).
- `WG6_INPUT` / `WG6_FORWARD` (`ip6tables`): bloqueia todo tráfego IPv6 na interface `wg0` quando o servidor não possui saída IPv6 pública.

## Referências oficiais

- Debian Wiki — nftables: <https://wiki.debian.org/nftables>
- Debian Wiki — Simple Private Tunnel VPN with WireGuard: <https://wiki.debian.org/SimplePrivateTunnelVPNWithWireGuard>
