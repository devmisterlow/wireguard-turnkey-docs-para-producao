# 03 — Auditoria Inicial (Fase 1)

## Regra crítica de privacidade e segurança

Durante a auditoria:
- **Nunca** exiba ou copie chaves privadas (`PrivateKey`), chaves públicas (`PublicKey`), *preshared keys* (`PresharedKey`) ou senhas.
- **Nunca** leia `/etc/inithooks.conf`, `~/.ssh/*` ou arquivos `*.key`/`*.pub`.
- Utilize o script [`scripts/audit.sh`](../scripts/audit.sh), que opera **100% em modo somente leitura** e mascara automaticamente linhas de chave com `[REDIGIDO]`.

## Status da auditoria no ambiente de referência

> **Transparência obrigatória:** itens que dependem de autenticação SSH interativa **não** são preenchidos com valores supostos.

| Item auditado | Status | Observação |
|---|---|---|
| Alcance ICMP e porta TCP `22` do servidor e do dispositivo de teste | **Verificado (local)** | Conectividade de rede local e TCP/22 abertos. |
| Banner SSH do servidor | **Verificado (externo)** | `OpenSSH_10.0p2 Debian-7+deb13u4` (indício forte de Debian 13 / Trixie — confirmar via `/etc/os-release`). |
| Banner SSH do dispositivo de teste | **Verificado (externo)** | `OpenSSH_10.0p2 Debian-7+deb13u4` (indício forte de Linux Debian 13, **não** Android — confirmar internamente antes de planejar Play Store). |
| Versão TurnKey Linux, kernel, interfaces, rotas, DNS | **Verificado (sanitizado)** | `turnkey-wireguard-19.1.1-trixie-amd64` (Debian 13.8, kernel `6.12`, `iptables v1.8.11 legacy`, `nftables` ausente). |
| Estado de `wg0`, `wg0.conf`, peers, `SaveConfig`, utilitários TurnKey | **Verificado (sanitizado)** | `wg0` já em `<VPN_GATEWAY>/24`; `wireguard-addclient` alocou `.0/32` ao 1º cliente, omitiu `/32` em `Address`, separou `AllowedIPs` por espaço e duplicou `DNS` 4x (`wg-quick save`). |
| Causa raiz de `/32` em `wg show` | **Comprovada** | Bug upstream de `get_next_ip()` em `/usr/local/bin/wireguard-addclient` — veja [INC-2026-12-29-01](../logs/INC-2026-12-29-01-turnkey-addclient-network-address.md). |
| `sysctl` forwarding, firewall, NAT, portas abertas | **Verificado e endurecido** | `net.ipv4.ip_forward = 1` em `/etc/sysctl.d/40-wireguard.conf`; política ampla substituída por chains isoladas `WG_INPUT`, `WG_FORWARD`, `WG_NAT`, `WG6_INPUT`, `WG6_FORWARD`. |
| SO, arquitetura, interface gráfica e Play Store no cliente | **PENDENTE** | Banner SSH externo indica Debian 13 Linux (confirmar internamente antes de planejar Play Store). |

## Como executar a auditoria do servidor

### 1. Conectar via SSH usando somente senha interativa — **[ADMIN]**
```bash
ssh -o PubkeyAuthentication=no -o PreferredAuthentications=password,keyboard-interactive -o IdentityAgent=none root@<SERVER_LAN_IP>
```
- **O que faz:** abre sessão SSH sem ler chaves locais.
- **Por que:** garante autenticação interativa por senha e evita acesso a agentes/chaves SSH.
- **Sintaxe / Parâmetros:** `-o PubkeyAuthentication=no` (desativa auth por chave); `-o PreferredAuthentications=password,keyboard-interactive` (usa senha no terminal); `-o IdentityAgent=none` (ignora `ssh-agent`).
- **Resultado esperado:** prompt de senha e acesso `root@...:~#`.
- **Erros possíveis:** `Permission denied` (senha inválida ou `PermitRootLogin` restrito em `sshd_config`).
- **Verificação:** prompt remoto exibido.
- **Desfazer:** `exit`.

### 2. Executar auditoria sanitizada — **[SERVIDOR]**
```bash
bash scripts/audit.sh | tee /root/audit-server-sanitizado.txt
```
- **O que faz:** coleta SO, kernel, TurnKey, interfaces, rotas, `ip rule`, pacotes, serviços systemd, ferramentas TurnKey, `wg show` (redigido), diretivas de `.conf` (redigidas), origem do prefixo `/32`, `sysctl`, `nftables`/`iptables` e `ss -tulpn`.
- **Por que:** gerar evidência completa antes de qualquer alteração, sem expor chaves ou senhas.
- **Conceitos de shell:** o pipe `|` envia a saída para `tee`, que simultaneamente mostra no terminal e salva em arquivo; `2>/dev/null` dentro do script oculta erros de comandos opcionais; `2>&1` captura erros úteis na saída.
- **Verificação:** confira visualmente que todas as linhas de chave aparecem como `[REDIGIDO]`.
- **Desfazer:** somente leitura; para remover o arquivo depois, `rm -f /root/audit-server-sanitizado.txt`.

## Auditoria do dispositivo de teste — **[CLIENTE]**

Não presuma que o dispositivo de teste é Android antes de confirmar:

```bash
uname -a && cat /etc/os-release 2>/dev/null; command -v getprop >/dev/null 2>&1 && getprop ro.build.version.release && getprop ro.product.model || echo "Nao e Android"; echo "DISPLAY=${DISPLAY:-vazio} WAYLAND=${WAYLAND_DISPLAY:-vazio}"
```
- **O que faz:** identifica kernel, arquitetura, distribuição Linux ou Android (`getprop`) e presença de sessão gráfica (`DISPLAY`/`WAYLAND_DISPLAY`).
- **Por que:** validar se suporta o aplicativo oficial da Google Play Store ou se exige `wireguard-tools` (`wg-quick`) em Linux.
- **Verificação:** saída explícita de Linux ou Android.
- **Desfazer:** não se aplica (somente leitura).

## Explicação sobre `&&`, `;`, variáveis e permissões

- **`cmd1 && cmd2`:** executa `cmd2` somente se `cmd1` retornar código `0` (sucesso).
- **`cmd1 ; cmd2`:** executa `cmd2` independentemente do resultado de `cmd1`.
- **`${VAR:-vazio}`:** usa o valor de `VAR`; se não existir ou estiver vazia, imprime `vazio`.
- **`sudo`:** eleva privilégios para `root` quando o usuário não é `root` (desnecessário se já estiver logado como `root`).
- **Permissões (`700` / `600`):** `700` (`drwx------`) em diretórios restringe acesso ao dono; `600` (`-rw-------`) em arquivos restringe leitura e escrita ao dono.
