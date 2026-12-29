# 12 — Diagnósticos e Tratamento de Erros (Fase 6)

> Nunca aplique uma correção sem compreender a causa raiz. Registre cada incidente real usando [`logs/incident-template.md`](../logs/incident-template.md).

## Incidentes típicos e roteiro de investigação

| Problema | Sintoma | Causas prováveis | Diagnóstico rápido (sem exibir chaves) | Correção típica |
|---|---|---|---|---|
| **Prefixo `/32` em `wg0`** | `ip addr show dev wg0` exibe `/32` em vez de `/24` | `Address = .../32` em `wg0.conf`, `SaveConfig = true`, hook `PreUp`/`PostUp` ou script externo | `ip -4 addr show dev wg0`, `grep -nE '^(Address|SaveConfig)' /etc/wireguard/wg0.conf` | Seguir [docs/06](06-configuracao-servidor.md) (backup + desativar `SaveConfig` + ajustar para `/24` + restart) |
| **Handshake inexistente** | `latest handshake` ausente em `wg show` | Endpoint/porta errados, *port-forward* UDP ausente no roteador, firewall bloqueando `WG_PORT/udp`, chaves não correspondentes, relógio dessincronizado | `ss -ulpn` no servidor; conferir `nft list ruleset`; `tcpdump -ni <WAN_IF> udp port <WG_PORT>`; `timedatectl` | Corrigir *port-forward* UDP, regra `INPUT`, `Endpoint`, relógio (NTP) ou refazer par de chaves |
| **Handshake OK, sem acesso à LAN** | `ping` na LAN falha; contador de handshake avança | `net.ipv4.ip_forward = 0`, `FORWARD` bloqueando `wg0 → <LAN_IF>`, falta rota de retorno no `LAN_ROUTER`, `AllowedIPs` sem `LAN_SUBNET` | `sysctl net.ipv4.ip_forward`; `nft list table inet wg_policy`; `ip route show` | Habilitar forwarding, liberar regra `CLIENT_LAN`, adicionar rota estática no roteador ou NAT de fallback |
| **`CLIENT_GATEWAY` sem Internet** | Handshake OK, mas sites não abrem | Falta `masquerade` no `postrouting`, `FORWARD` bloqueando `wg0 → <WAN_IF>`, DNS apontando para IP interno bloqueado | `nft list table inet wg_policy` (ver contadores de `drop`!); checar `DNS =` no perfil | Adicionar `masquerade`, conferir ordem das regras `FORWARD` e usar DNS público (`1.1.1.1, 9.9.9.9`) |
| **`CLIENT_GATEWAY` ainda acessa LAN ou SSH** | `ping`/SSH para `LAN_SUBNET` ou `VPN_GATEWAY` responde | Regra de `accept` colocada **antes** do `drop`; falta bloqueio em `INPUT` para `wg0`; tabela concorrente liberando antes | `nft list ruleset` completo + testar contadores | Colocar regras `drop` no topo de `INPUT`/`FORWARD` e revisar tabelas concorrentes |
| **`AllowedIPs` conflitantes** | Dois peers perdem tráfego alternadamente ou erro ao subir | Mesmo IP/prefixo atribuído a dois `[Peer]` no servidor | `bash scripts/validate-config.sh /etc/wireguard/wg0.conf` | Atribuir um `/32` único por peer no bloco correto (`/25`) |
| **Sub-redes sobrepostas** | Rota incorreta ou perda de conectividade LAN/Docker | `VPN_SUBNET` colide com `LAN_SUBNET` ou `docker0` | `ip route show` | Escolher `VPN_SUBNET` disjunta de todas as redes locais |
| **Vazamento IPv6 / DNS** | Teste externo mostra IPv6 ou DNS da operadora | `AllowedIPs` sem `::/0` ou sem `DNS =` explícito | Testar DNS/IPv6 no cliente conectado | Avaliar política IPv6 de [docs/08](08-vpn-gateway.md) e definir DNS público |
| **Interface não sobe no boot** | Após reboot, `wg0` não existe | `wg-quick@wg0` não habilitado ou módulo ausente (LXC) | `systemctl status wg-quick@wg0 --no-pager` e `journalctl -u wg-quick@wg0 -n 50` | `systemctl enable wg-quick@wg0` ou corrigir suporte ao kernel/LXC |
| **Conflito de porta UDP** | `Address already in use` | Outro processo escutando em `WG_PORT/udp` | `ss -ulpn` | Encerrar serviço conflitante ou alterar `ListenPort` + `Endpoint` |

## Dica prática: `tcpdump` para isolar a camada do erro

No **[SERVIDOR]** (requer `tcpdump`), verifique se pacotes UDP externos chegam na interface física:
```bash
tcpdump -ni <WAN_IF> udp port <WG_PORT> -c 10
```
- **O que faz:** captura até 10 datagramas UDP (`-c 10`) sem resolver nomes (`-n`) na interface `-i <WAN_IF>`.
- **Interpretação:** se nenhum pacote aparece ao conectar pelo cliente externo, o problema está **antes** do WireGuard (roteador/NAT/ISP/Endpoint). Se aparece entrada sem saída, verifique chaves, `INPUT` ou `ListenPort`.
