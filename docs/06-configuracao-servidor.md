# 06 — Configuração do Servidor e Correção `/32` → `/24`

## 1. O problema: `VPN_GATEWAY/24` configurado, mas `/32` exibido em `wg0`

> **Achado real documentado:** no appliance TurnKey Linux `19.1.1`, além de checar o endereço da interface `wg0`, confira o bug upstream em `/usr/local/bin/wireguard-addclient` registrado em [`INC-2026-12-29-01`](../logs/INC-2026-12-29-01-turnkey-addclient-network-address.md) (ele pode alocar `.0/32` ao primeiro cliente, omitir `/32` em `Address`, separar `AllowedIPs` por espaço e duplicar `DNS =` ao chamar `wg-quick save`). Para criar/gerenciar clientes sem esses bugs, utilize [`scripts/wireguard-menu.sh`](../scripts/wireguard-menu.sh).

Ao configurar o appliance TurnKey Linux WireGuard com um endereço de servidor `/24` (ex.: `10.200.0.1/24`), pode ocorrer de o servidor apresentar `10.200.0.1/32` na interface `wg0`.

### Consequência prática no roteamento Linux

- **Com `VPN_GATEWAY/24` (ex.: `10.200.0.1/24`):** o kernel instala automaticamente a rota conectada da sub-rede (`proto kernel`):
  ```text
  10.200.0.0/24 dev wg0 proto kernel scope link src 10.200.0.1
  ```
- **Com `VPN_GATEWAY/32` (ex.: `10.200.0.1/32`):** nenhuma rota `/24` automática é criada pelo kernel; apenas rotas `/32` por peer existem (inseridas pelo `wg-quick` a partir dos `AllowedIPs`). Isso gera divergência em relação à arquitetura planejada e pode causar falhas em verificações baseadas na rota de sub-rede ou ferramentas de monitoramento.

### Causas possíveis (sempre investigar antes de editar!)

1. `Address = VPN_GATEWAY/32` escrito literalmente em `/etc/wireguard/wg0.conf` (pelo `inithooks/bin/wireguard.py`, por normalização de script ou edição manual).
2. `SaveConfig = true` ativo em `wg0.conf`: quando `wg-quick down wg0` executa, ele regrava o arquivo com o estado *em memória* — desfazendo alterações feitas manualmente com a interface ativa!
3. Sobrescrita externa por `PreUp`/`PostUp` em `wg0.conf`, `/etc/network/interfaces*`, `systemd-networkd` ou drop-in em `/etc/systemd/system/wg-quick@wg0.service.d/`.
4. Interface `wg0` criada manualmente fora do `wg-quick@wg0.service` (estado divergente entre disco e kernel).

## 2. Procedimento seguro de diagnóstico, backup e correção

Todos os comandos abaixo devem ser executados no **[SERVIDOR]** (`root`).

### Passo 1 — Diagnosticar a origem (somente leitura, sem exibir chaves)
```bash
ip -4 addr show dev wg0 && ip route show dev wg0 && grep -nE '^(Address|SaveConfig|PreUp|PostUp|PreDown|PostDown|Table)' /etc/wireguard/wg0.conf
```
- **O que faz / por que:** compara o endereço real no kernel (`ip -4 addr`), as rotas de `wg0` e as diretivas estruturais de `wg0.conf` (sem ler `PrivateKey`/`PublicKey`/`PresharedKey`).
- **Se `wg0.conf` já tiver `/24` mas `ip addr` mostrar `/32`:** **pare** e verifique `PreUp`/`PostUp`, `/etc/network/interfaces*`, `/etc/systemd/network/` e `/etc/systemd/system/wg-quick*` antes de editar (use `scripts/audit.sh`).
- **Se `wireguard.py` for a origem:** registre no log de incidentes (`logs/incident-template.md`); não reexecute `wireguard.py` sobre peers existentes (risco de sobrescrita).

### Passo 2 — Backup obrigatório antes de alterar
```bash
bash scripts/backup.sh
```
*(Ou manualmente: `install -d -m 700 /root/backup-wg && cp -a /etc/wireguard "/root/backup-wg/wireguard-$(date +%Y%m%d-%H%M%S)"`.)*
- **Verificação:** confirme que o diretório de backup foi criado com permissão `700` e manifest SHA-256.

### Passo 3 — Desativar `SaveConfig = true` (se presente) e ajustar `/32` → `/24`

> **Risco:** reiniciar `wg-quick@wg0` interrompe túneis ativos por ~1 segundo. Execute em janela apropriada.

1. Se o Passo 1 mostrou `SaveConfig = true`, edite `wg0.conf` definindo `SaveConfig = false` **antes** de reiniciar (caso contrário, `systemctl restart` salvará o `/32` em memória de volta para o disco!).
2. Substitua apenas o prefixo `/32` do endereço do servidor (exemplo usando placeholder `<VPN_GATEWAY_ESCAPED>`, p. ex. `10\.200\.0\.1`):
```bash
cp -a /etc/wireguard/wg0.conf /etc/wireguard/wg0.conf.bak && sed -i -E 's/^([[:space:]]*Address[[:space:]]*=[[:space:]]*10\.200\.0\.1)\/32\b/\1\/24/' /etc/wireguard/wg0.conf && grep -nE '^[[:space:]]*(Address|SaveConfig)[[:space:]]*=' /etc/wireguard/wg0.conf
```
- **O que faz:** cria cópia `.bak` preservando permissões (`-a`), troca apenas `/32` por `/24` na linha `Address =` (preservando `[Peer]`, chaves e `ListenPort`) e imprime o resultado.
- **Parâmetros:** `-i` (edição *in-place*); `-E` (regex estendida); `\b` (limite de palavra); `\1` (mantém exatamente o trecho capturado antes de `/32`).
- **Atenção:** substitua `10\.200\.0\.1` pelo seu endereço `VPN_GATEWAY` real (escapando pontos com `\.`). Se a linha tiver IPv6 junto (ex.: vírgula), a regex preserva o restante da linha após `/24`.

### Passo 4 — Validar arquivo e reiniciar serviço
```bash
bash scripts/validate-config.sh /etc/wireguard/wg0.conf && systemctl restart wg-quick@wg0 && systemctl enable wg-quick@wg0
```
- **O que faz:** valida sintaxe, permissões e prefixo `/24` (sem exibir chaves), reinicia `wg-quick@wg0` e garante persistência no boot (`enable`).

### Passo 5 — Confirmar correção e persistência
```bash
systemctl is-active wg-quick@wg0 && systemctl is-enabled wg-quick@wg0 && ip -4 addr show dev wg0 && ip route show dev wg0
```
- **Resultado esperado:**
  - `active` e `enabled`.
  - `inet <VPN_GATEWAY>/24 scope global wg0`.
  - Rota de sub-rede `proto kernel`: `<VPN_SUBNET> dev wg0 proto kernel scope link src <VPN_GATEWAY>` + rotas `/32` dos peers.
- **Implicação sobre peers existentes:** peers configurados com `AllowedIPs = <IP_DO_PEER>/32` continuam funcionando normalmente — o `/32` **nos peers** está correto (identifica um único cliente no *Cryptokey Routing*). Apenas o **servidor (`[Interface] Address`)** deve ser `/24`.

### Passo 6 — Reversão (Rollback)
```bash
cp -a /etc/wireguard/wg0.conf.bak /etc/wireguard/wg0.conf && systemctl restart wg-quick@wg0
```

## 3. Habilitar encaminhamento IPv4 (kernel)

No **[SERVIDOR]**:
```bash
printf 'net.ipv4.ip_forward = 1\n' > /etc/sysctl.d/99-wireguard.conf && sysctl --system | grep 'net.ipv4.ip_forward'
```
- **O que faz:** grava a diretiva de encaminhamento em arquivo persistente (`/etc/sysctl.d/99-wireguard.conf`) e recarrega todos os arquivos `sysctl`.
- **Explicação de `>`:** redirecionamento que cria/sobrescreve o arquivo com o texto enviado pelo `printf`.
- **Verificação:** deve exibir `net.ipv4.ip_forward = 1`.
- **Desfazer:** `rm -f /etc/sysctl.d/99-wireguard.conf && sysctl -w net.ipv4.ip_forward=0`.

## Referências oficiais

- `wg-quick(8)` / Quick Start: <https://www.wireguard.com/quickstart/>
- Debian Wiki — WireGuard: <https://wiki.debian.org/WireGuard>
- Kernel Linux `ip-sysctl`: <https://www.kernel.org/doc/>
