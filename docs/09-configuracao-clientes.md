# 09 — Configuração de Clientes (Geração de Chaves, Linux e Android)

## 1. Geração segura de par de chaves (uma por cliente!)

> **Regra:** cada perfil (`CLIENT_LAN`, `CLIENT_GATEWAY`) recebe seu próprio par de chaves exclusivo. **Nunca** reutilize chaves privadas e **nunca** trafegue chaves privadas em chat, e-mail em texto claro ou Git.

No dispositivo **[CLIENTE]** (preferível — assim a chave privada nunca sai do cliente) ou em diretório protegido (`chmod 700`) no **[SERVIDOR]**:

```bash
umask 077 && wg genkey | tee client.key | wg pubkey > client.pub && wg genpsk > client.psk
```
- **O que faz:** gera chave privada (`client.key`), deriva a chave pública (`client.pub`) e gera uma *preshared key* opcional (`client.psk`) com permissão restritiva (`600`).
- **Por que:** `umask 077` impede que os arquivos nasçam legíveis por outros usuários, evitando exposição mesmo durante um único milissegundo.
- **Explicação de `|`, `tee` e `>`:** o pipe `|` encadeia a saída de `wg genkey` para `tee` (que grava `client.key` e repassa para o próximo comando), `wg pubkey` calcula a chave pública correspondente e `>` grava o resultado em `client.pub`.
- **Parâmetros:** `genkey` (chave privada Curve25519 aleatória); `pubkey` (deriva chave pública a partir da privada via *stdin*); `genpsk` (gera chave simétrica de 256 bits para reforço pós-quântico).
- **Onde executar:** **[CLIENTE]** ou **[SERVIDOR]** (nunca em pasta sincronizada em nuvem ou Git).
- **Resultado esperado:** três arquivos com permissão `-rw-------` (`600`).
- **Erros possíveis:** `wg: command not found` (instale `wireguard-tools`).
- **Verificação:** `ls -la client.key client.pub client.psk` (não exiba o conteúdo com `cat` em logs compartilhados!).
- **Desfazer:** `shred -u client.key client.psk client.pub` (ou `rm -f`).

*(Apenas a **chave pública** — e a PSK se adotada — é cadastrada no `[Peer]` do servidor; a **chave privada** permanece exclusivamente no dispositivo cliente.)*

## 2. Importação no **[APP ANDROID]** (aplicativo oficial WireGuard)

> **Pré-requisito:** confirmar que o dispositivo realmente é Android com Google Play Store disponível. Não tente controlar a interface gráfica Android via SSH sem ferramenta apropriada e autorização explícita.

1. Abra a **Google Play Store** no dispositivo Android.
2. Pesquise e instale o aplicativo oficial **WireGuard** (WireGuard Development Team).
3. Transfira o arquivo `.conf` de forma segura (cabo USB local ou QR code temporário HTTPS gerado pelo appliance TurnKey via `/var/www/wireguard/bin/addprofile <nome>` — **apague** o arquivo após importar).
4. No app **WireGuard**, toque em **`+`**:
   - **Criar a partir de arquivo ou arquivo zip** → selecione o perfil `client-lan.conf` (ou `client-gateway.conf`).
   - Ou **Ler código QR** → aponte a câmera para o QR code temporário exibido localmente.
5. Teste **um perfil por vez** no mesmo aparelho (o Android só permite um túnel `VpnService` ativo simultaneamente):
   - Ative `CLIENT_LAN`, execute os testes de [`tests/connectivity.md`](../tests/connectivity.md) e [`tests/routing.md`](../tests/routing.md).
   - Desative `CLIENT_LAN`, ative `CLIENT_GATEWAY` e execute os testes de [`tests/firewall.md`](../tests/firewall.md).
6. Para validar operação **simultânea**, ative `CLIENT_LAN` em um dispositivo e `CLIENT_GATEWAY` em outro ao mesmo tempo.

## 3. Uso em **[CLIENTE]** Linux (ex.: Debian)

Se o dispositivo de teste for Linux (não Android), utilize `wireguard-tools`:

1. Instale `wireguard-tools` (e `resolvconf`/`systemd-resolved` caso o perfil tenha `DNS =`).
2. Copie o perfil com permissão `600` para `/etc/wireguard/wg-lan.conf` (ou `wg-gw.conf`).
3. Ative e teste **um por vez** (ou verifique conflito de `AllowedIPs` se ambos usarem rotas conflitantes no mesmo host):
```bash
sudo wg-quick up wg-lan
```
- **O que faz / por que:** cria a interface `wg-lan`, aplica `Address`, configura chaves/peers, adiciona rotas via `AllowedIPs` e configura DNS se especificado.
- **Resultado esperado:** interface `wg-lan` ativa e handshake estabelecido após primeiro pacote.
- **Erros possíveis:** `resolvconf: command not found` quando `DNS =` está presente; `RTNETLINK answers: File exists` em caso de rota conflitante.
- **Verificação:** `ip -br addr show wg-lan` e `sudo wg show wg-lan | sed -E 's/^([[:space:]]*(peer|public key|private key|preshared key):).*/\1 [REDIGIDO]/I'`.
- **Desfazer:** `sudo wg-quick down wg-lan`.

## 4. `PersistentKeepalive`

Configure `PersistentKeepalive = 25` **no cliente** quando ele estiver atrás de NAT, CGNAT ou rede móvel (envia keepalive a cada 25 s para manter o mapeamento UDP aberto no roteador/operadora). No servidor com IP/porta acessível externamente, **não** é necessário.
