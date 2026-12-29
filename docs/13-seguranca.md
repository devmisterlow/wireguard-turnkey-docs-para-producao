# 13 — Revisão de Segurança (Fase 10)

## Controles obrigatórios implementados no desenho

| Controle | Implementação | Status |
|---|---|---|
| **Chaves privadas exclusivas** | Um par `genkey`/`pubkey` por peer (`CLIENT_LAN` e `CLIENT_GATEWAY` nunca compartilham chaves) | Projetado — confirmar no servidor |
| **Permissões restritivas** | `/etc/wireguard` → `700`; `*.conf`, `*.key`, `*.psk` → `600`; `/root/backup-wg` → `700` | Projetado — validar via `health-check.sh` |
| **Isolamento entre clientes** | `CLIENT_GATEWAY` bloqueado de alcançar `CLIENT_LAN` e outros `CLIENT_GATEWAY` (bidirecional em `FORWARD`) | Projetado — validar via `tests/firewall.md` |
| **Bloqueio de admin no gateway** | `INPUT` em `wg0` descarta todo tráfego de `CLIENT_GATEWAY_POOL` (SSH, Webmin, HTTP/HTTPS, DNS, ICMP) | Projetado — validar via `tests/firewall.md` |
| **Anti-spoofing interno** | *Cryptokey Routing* do WireGuard + `AllowedIPs = <IP>/32` único por peer no servidor | Projetado — validar via `validate-config.sh` |
| **Exposição mínima de portas** | Somente `WG_PORT/udp` exposta externamente; `22/tcp`, `80/tcp`, `443/tcp`, `12321/tcp` restritas à LAN / `CLIENT_LAN` | **PENDENTE** confirmação no roteador e servidor |
| **Hardening SSH** | Desabilitar login por senha após implantar método seguro gerenciado, restringir `PermitRootLogin`, usar `fail2ban` se exposto | **PENDENTE** revisão operacional |
| **Reforço pós-quântico opcional** | `PresharedKey` exclusiva por peer (`wg genpsk`) | Recomendado |
| **Ausência de segredos no Git** | `.gitignore` restritivo + exemplos sanitizados com placeholders | **Aprovado** no repositório |

## Procedimento de revogação de peer comprometido

No **[SERVIDOR]**:
1. Faça backup com `bash scripts/backup.sh`.
2. Remova (ou comente) o bloco `[Peer]` do cliente comprometido em `/etc/wireguard/wg0.conf`.
3. Aplique imediatamente sem derrubar os demais clientes (alternativa ao `restart`):
   ```bash
   wg syncconf wg0 <(wg-quick strip wg0)
   ```
   - **O que faz:** sincroniza apenas o estado WireGuard em tempo de execução com `wg0.conf` (removendo o peer instantaneamente).
   - **Explicação de `<(...)`:** *process substitution* — passa a saída filtrada de `wg-quick strip wg0` (sem diretivas de `Address`/`SaveConfig`/`PostUp`) como arquivo virtual ao `wg syncconf`.
4. Remova o arquivo `/etc/wireguard/clients/<cliente>.conf` e registre em `logs/incident-template.md`.

## Rotação periódica de chaves

Planeje rotação periódica (ex.: anual ou imediatamente após suspeita de vazamento ou desligamento de colaborador):
1. Gere novo par no cliente (sem sobrescrever antes da janela).
2. Substitua a chave pública do `[Peer]` no servidor em janela controlada e execute `wg syncconf wg0 <(wg-quick strip wg0)`.
3. Valide handshake e conectividade, depois descarte a chave antiga com `shred -u`.

## Logs, monitoramento e atualizações

- Mantenha atualizações de segurança Debian/TurnKey em dia (`apt update && apt upgrade` após backup em janela de manutenção).
- Execute `scripts/health-check.sh` periodicamente para auditar status do serviço, prefixo `/24`, encaminhamento, regras `nftables` e idade do último handshake (sem exibir chaves).
- Use `journalctl -u wg-quick@wg0` e `nft` `counter` (e opcionalmente `log prefix "wg-gw-drop: " limit rate 5/minute`) para auditoria sem saturar disco.
