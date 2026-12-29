# Exemplos de Configuração (Sanitizados)

Os arquivos em [`examples/`](examples/) são **modelos didáticos sanitizados**. Não contêm chaves criptográficas válidas, senhas nem endereços IP reais do ambiente.

## Arquivos incluídos

| Arquivo | Destino real no servidor/cliente | Função |
|---|---|---|
| `examples/server.conf.example` | `/etc/wireguard/wg0.conf` (`chmod 600`) | Interface única `wg0` (`VPN_GATEWAY/24`) com dois sub-blocos `/25` disjuntos. |
| `examples/client-lan.conf.example` | Perfil do dispositivo `CLIENT_LAN` | Modelo 1 (*Split-Tunnel*): acessa `LAN_SUBNET` e `CLIENT_LAN_POOL`. |
| `examples/client-gateway.conf.example` | Perfil do dispositivo `CLIENT_GATEWAY` | Modelo 2 (*Full-Tunnel*): `0.0.0.0/0` com DNS público e isolamento total. |
| `examples/nftables-wg-policy.conf.example` | Integrar em `/etc/nftables.conf` ou drop-in validado | Regras `INPUT`, `FORWARD` e `NAT/masquerade` para os dois modelos. |

## Placeholders utilizados

| Placeholder / Faixa fictícia | Significado |
|---|---|
| `10.200.0.1/24` (`VPN_GATEWAY/24`) | Endereço IPv4 fictício do servidor WireGuard na VPN. |
| `10.200.0.0/25` (`CLIENT_LAN_POOL`) | Pool fictício dos peers `CLIENT_LAN` (`.1` servidor, `.2`–`.126` clientes). |
| `10.200.0.128/25` (`CLIENT_GATEWAY_POOL`) | Pool fictício dos peers `CLIENT_GATEWAY` (`.129`–`.254` clientes). |
| `172.30.10.0/24` (`LAN_SUBNET`) | Sub-rede LAN interna fictícia. |
| `203.0.113.10` (`SERVER_PUBLIC_ENDPOINT`) | IP público fictício reservado para documentação (RFC 5737). |
| `<LAN_IF>` / `<WAN_IF>` | Nome real da(s) interface(s) física(s) do servidor (ex.: `eth0`). |
| `<WG_PORT>` | Porta UDP de escuta do WireGuard (padrão TurnKey documentado: `51820`). |

## Regras de segurança

1. **Nunca** copie arquivos reais (`wg0.conf`, `*.conf`, `*.key`, `*.pub`) para dentro deste repositório.
2. **Nunca** gere nem compartilhe a mesma chave privada entre clientes diferentes.
3. No servidor Linux, mantenha `/etc/wireguard` com permissão `700` (`drwx------`) e arquivos `.conf`/`.key` com `600` (`-rw-------`).
4. Antes de ativar em produção, execute `scripts/validate-config.sh` localmente no servidor (ele não imprime valores de chave).
