# 15 — Checklist de Preparação para Produção

> **REGRA FINAL:** este projeto **NÃO** pode ser classificado como pronto para produção enquanto qualquer item crítico abaixo estiver marcado como `[ ]` (pendente) ou falhar em teste real.

**Classificação atual:** `PENDENTE — AGUARDANDO VALIDAÇÃO EM AMBIENTE REAL`

## 1. Infraestrutura e configuração do servidor
- [ ] Auditoria completa (`scripts/audit.sh`) executada e revisada (sem exposição de chaves).
- [ ] Origem do prefixo `/32` identificada e documentada em `logs/`.
- [ ] `wg0` corrigido para `VPN_GATEWAY/24` com `SaveConfig = false` (se aplicável).
- [ ] Persistência confirmada após `systemctl restart wg-quick@wg0` **e** após reboot do servidor.
- [ ] Rota de kernel `<VPN_SUBNET> dev wg0 proto kernel` presente.
- [ ] `net.ipv4.ip_forward = 1` persistente em `/etc/sysctl.d/99-wireguard.conf`.
- [ ] `scripts/validate-config.sh` executado sem erros no `wg0.conf` real e nos perfis de cliente.

## 2. Firewall, isolamento e rede
- [ ] Regras `nftables` integradas sem conflito com tabelas existentes e persistentes via `nftables.service`.
- [ ] Apenas `WG_PORT/udp` exposta na borda/roteador (SSH, Webmin e HTTP/HTTPS **não** expostos na Internet).
- [ ] `CLIENT_LAN` acessa `LAN_SUBNET`, servidor (serviços autorizados) e peers `CLIENT_LAN`; Internet sai fora do túnel.
- [ ] `CLIENT_GATEWAY` acessa Internet via NAT WAN e **não** acessa `LAN_SUBNET`, RFC1918, peers VPN nem portas admin do servidor (`INPUT`).
- [ ] Isolamento bidirecional confirmado (`CLIENT_LAN` também **não** acessa `CLIENT_GATEWAY`).
- [ ] Contadores `nft` comprovam bloqueios ativos nos testes negativos.
- [ ] Tratamento de DNS e IPv6 no `CLIENT_GATEWAY` testado e aprovado (sem vazamentos).

## 3. Segurança, chaves e governança
- [ ] Permissões confirmadas: `/etc/wireguard` (`700`), `*.conf`/`*.key`/`*.psk` (`600`), `/root/backup-wg` (`700`).
- [ ] Chaves privadas exclusivas para cada peer (zero compartilhamento).
- [ ] Atualizações de segurança do Debian/TurnKey aplicadas e revisadas.
- [ ] Revisão de hardening SSH (chaves/senhas fortes, `PermitRootLogin`, acesso restrito).
- [ ] Backup real criado (`scripts/backup.sh`) e restauração testada.
- [ ] Procedimento de revogação e rotação de chaves conhecido pela operação.
- [ ] Repositório Git verificado: zero chaves, zero senhas e zero IPs reais versionados.

## 4. Aceitação final e release
- [ ] Todos os critérios de [`tests/acceptance.md`](../tests/acceptance.md) aprovados com evidências sanitizadas.
- [ ] Ambos os modelos testados em operação **simultânea**.
- [ ] Tag `v1.0.0` criada em `main` somente após aprovação integral acima.
