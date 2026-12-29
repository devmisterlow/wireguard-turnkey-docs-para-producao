# 04 — Requisitos Técnicos e Operacionais

## Requisitos de sistema (servidor)

| Item | Requisito | Status / Verificação |
|---|---|---|
| Sistema Operacional | TurnKey Linux baseado em Debian (suporte nativo a WireGuard no kernel Linux ≥ 5.6) | Confirmar com `/etc/os-release` e `/etc/turnkey_version` |
| Pacotes | `wireguard-tools`, `nftables`, `iproute2`, `python3` (para `validate-config.sh`) | Confirmar com `dpkg -l` |
| Privilégios | Acesso `root` (ou `sudo`) para `/etc/wireguard`, `sysctl`, `nft` e `systemctl` | Em contêiner LXC (ex.: Proxmox), validar suporte ao módulo `wireguard` no host e permissão de criação de interface `tun`/`wireguard` |
| Rede | IP LAN estático no servidor, ausência de conflito de sub-redes (LAN, Docker, VPN) | Verificar `ip -br addr` e `ip route show` |
| Borda / Roteador | Encaminhamento (*port-forward*) de `WG_PORT/udp` para `SERVER_LAN_IP` para acesso externo | Obrigatório para clientes fora da LAN |

> **Nota sobre contêineres LXC:** segundo relatos documentados na comunidade TurnKey/Proxmox, se o servidor rodar em LXC sem privilégios adequados ou sem o módulo WireGuard ativo no host, `wg-quick` pode falhar ao criar `wg0`. Verifique o ambiente de virtualização na auditoria.

## Requisitos de cliente

- **Android:** aplicativo oficial **WireGuard** instalado pela Google Play Store (sem automação não autorizada da interface gráfica via SSH).
- **Linux (Debian/Ubuntu/Fedora etc.):** pacote `wireguard-tools` (`wg-quick`) e utilitário DNS compatível (`resolvconf` ou `systemd-resolved` quando o campo `DNS =` for usado).
- **Par de chaves exclusivo** para cada perfil (`CLIENT_LAN` e `CLIENT_GATEWAY` **nunca** compartilham chave privada).

## Requisitos funcionais obrigatórios

1. **`CLIENT_LAN`:** acesso à `LAN_SUBNET`, serviços autorizados do servidor e peers `CLIENT_LAN`; Internet fora do túnel (*Split-Tunnel*).
2. **`CLIENT_GATEWAY`:** todo IPv4 (`0.0.0.0/0`) pela Internet via servidor + NAT; **zero** acesso à `LAN_SUBNET`, RFC1918, peers VPN e administração interna do servidor.
3. **Operação simultânea:** ambos os perfis ativos ao mesmo tempo sem conflitos de rota, `AllowedIPs` ou firewall.
4. **Endereçamento correto e persistente:** `wg0` configurado como `VPN_GATEWAY/24` (não `/32`), mantido após `systemctl restart wg-quick@wg0` e reboot.
5. **Isolamento bidirecional:** `CLIENT_LAN` também não alcança `CLIENT_GATEWAY`.

## Requisitos não funcionais e de segurança

- Nenhuma senha ou chave privada em scripts, logs, mensagens de chat ou Git.
- Backup protegido (`chmod 700`/`600`) antes de qualquer alteração.
- Rollback testável e documentado para cada mudança.
- Tratamento explícito de DNS e IPv6 no perfil `CLIENT_GATEWAY` para mitigar vazamentos.
