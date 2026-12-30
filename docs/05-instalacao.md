# 05 — Instalação e Ferramentas Nativas do TurnKey Linux

## Regra: não reinstalar sem necessidade

Se o servidor TurnKey Linux já possuir `wireguard-tools` instalado e a interface `wg0` configurada, **não reinstale** o WireGuard nem execute novamente o assistente de inicialização por cima de uma configuração funcional (isso pode regenerar chaves ou sobrescrever peers existentes).

## Como o TurnKey Linux gerencia o WireGuard (comportamento documentado)

> Os caminhos abaixo refletem a documentação/repositório upstream do appliance TurnKey WireGuard (`turnkeylinux-apps/wireguard`). Sempre confirme a existência na versão instalada via [`scripts/audit.sh`](../scripts/audit.sh).

| Ferramenta nativa TurnKey | Função documentada |
|---|---|
| `/usr/lib/inithooks/bin/wireguard.py` | Script de primeira inicialização (*inithook*): gera configuração inicial de `wg0.conf` a partir do CIDR virtual e do endereço externo do servidor. |
| `wireguard-addclient <nome> [sub-rede]` | Cria par de chaves exclusivo do cliente, atribui próximo IP livre, adiciona bloco `[Peer]` em `/etc/wireguard/wg0.conf` e grava `/etc/wireguard/clients/<nome>.conf`. |
| `confconsole` | Painel em modo texto do TurnKey (menu *Advanced → Addclient*), que aciona `wireguard-addclient`. |
| `/var/www/wireguard/bin/addprofile <nome>` | Gera URL temporária HTTPS com QR code para importação no app móvel WireGuard (expirados limpos por `/etc/cron.hourly/wireguard-profiles-delexpired`). |

## Instalação em um servidor Debian / TurnKey limpo (referência)

Execute no **[SERVIDOR]** somente se `command -v wg` e `command -v nft` indicarem ausência:

```bash
apt update && apt install -y wireguard-tools nftables iproute2 python3
```
- **O que faz:** atualiza o índice de pacotes APT e instala ferramentas WireGuard, `nftables`, `iproute2` (`ip`) e `python3`.
- **Por que:** garantir suporte a gerenciamento de túneis, roteamento, firewall e validação de configuração.
- **Parâmetros:** `update` (lê repositórios); `install -y` (instala confirmando automaticamente prompts); `&&` (só instala se `update` tiver sucesso).
- **Resultado esperado:** `wg --version` e `nft --version` retornam as versões instaladas.
- **Erros possíveis:** falta de acesso à Internet/repositórios ou pacote bloqueado (`dpkg --configure -a`).
- **Verificação:** `command -v wg wg-quick nft ip python3`.
- **Desfazer:** não recomendado remover pacotes do sistema em uso; use snapshot antes de instalar em ambiente crítico.

## Portas padrão documentadas do appliance TurnKey WireGuard

| Porta / Protocolo | Serviço | Exposição recomendada |
|---|---|---|
| `51820/udp` (`WG_PORT`) | WireGuard (transporte criptografado) | Aberta para acesso remoto VPN |
| `22/tcp` | SSH | Restrita à LAN / `CLIENT_LAN` autorizado |
| `80/tcp`, `443/tcp` | Interface web / download temporário de perfil | Restrita à LAN / `CLIENT_LAN` (ou uso pontual) |
| `12321/tcp` | Webmin | Restrita à LAN / `CLIENT_LAN` autorizado |

**Importante:** no perfil `CLIENT_GATEWAY`, **todas** essas portas administrativas no servidor ficam bloqueadas via chain `INPUT` na interface `wg0`.

## Encaminhamento de porta no roteador de borda (ex.: OpenWrt LuCI)

Para clientes externos acessarem o servidor atrás de NAT:

| Campo | Configuração recomendada |
|---|---|
| **Restrict to address family** | `IPv4 only` |
| **Protocol** | **Somente `UDP`** (nunca abrir `TCP` — WireGuard usa apenas UDP) |
| **Source zone** | `wan` (ex.: `pppoe-wan`) |
| **External port / Internal port** | `WG_PORT` (ex.: `51820`) → `WG_PORT` (`51820`) |
| **Destination zone** | `lan` |
| **Internal IP address** | `SERVER_LAN_IP` (crie **reserva DHCP / Static Lease** no roteador!) |

> **Atenção a CGNAT e PPPoE:** confirme se o IPv4 da interface WAN do roteador coincide com o `Endpoint` público (se for `100.64.x.x`, há CGNAT). Em conexões **PPPoE** (MTU `1492`), caso sites HTTPS travem pelo túnel com `MTU = 1420`, reduza para **`MTU = 1412`** (ou `1380` para folga em redes móveis) usando a opção `10` de [`scripts/wireguard-menu.sh`](../scripts/wireguard-menu.sh).

## Referências oficiais

- TurnKey Linux Docs: <https://www.turnkeylinux.org/docs>
- WireGuard Installation / Quick Start: <https://www.wireguard.com/quickstart/>
- Debian Wiki — WireGuard: <https://wiki.debian.org/WireGuard>
