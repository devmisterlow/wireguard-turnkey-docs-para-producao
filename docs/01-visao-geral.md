# 01 — Visão Geral do Projeto

## Objetivo

Projetar, implantar, validar e documentar uma infraestrutura **WireGuard VPN** em servidor **TurnKey Linux (Debian)** capaz de atender **simultaneamente** dois perfis operacionais distintos e isolados:

| Modelo | Perfil | Objetivo | Roteamento no cliente | Acesso à LAN e peers | Saída de Internet |
|---|---|---|---|---|---|
| **Modelo 1** | `CLIENT_LAN` | Acesso à infraestrutura interna | *Split-Tunnel* (`LAN_SUBNET`, `CLIENT_LAN_POOL`) | **Sim** (LAN autorizada, servidor autorizado, peers `CLIENT_LAN`) | Conexão original do cliente |
| **Modelo 2** | `CLIENT_GATEWAY` | Gateway de saída seguro | *Full-Tunnel* (`0.0.0.0/0`) | **Bloqueado** (LAN, RFC1918, todos os peers e admin do servidor) | Servidor VPN com NAT (*Masquerading*) na WAN |

## Escopo e princípios de engenharia

- **Integridade da infraestrutura existente:** nunca reinstalar WireGuard nem substituir ferramentas nativas do TurnKey Linux sem justificativa técnica comprovada.
- **Menor privilégio e isolamento:** separar claramente permissões de `CLIENT_LAN` e `CLIENT_GATEWAY`, com bloqueio bidirecional entre os perfis.
- **Segurança por padrão:** chaves privadas exclusivas por cliente, permissões restritivas (`700`/`600`), nenhuma credencial ou IP real no Git.
- **Evidência acima de suposição:** nenhum teste é declarado aprovado sem evidência real; o status de produção só é concedido após validação completa.

## Convenção de ambientes nos comandos

Em toda esta documentação os comandos identificam explicitamente **onde** devem ser executados:

- **[SERVIDOR]:** shell administrativo (`root`) do servidor `wg-server.example`.
- **[ADMIN]:** computador administrador usado para acesso SSH, versionamento Git e revisão.
- **[CLIENTE]:** dispositivo de teste (Linux ou Android) usado para validar os perfis.
- **[APP ANDROID]:** aplicativo oficial **WireGuard** da Google Play Store.

## Referências oficiais

- WireGuard: <https://www.wireguard.com/>
- Quick Start: <https://www.wireguard.com/quickstart/>
- TurnKey Linux Docs: <https://www.turnkeylinux.org/docs>
- Debian Docs: <https://www.debian.org/doc/>
