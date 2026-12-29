# Testes de Conectividade

> **Status geral:** `PENDENTE — NÃO EXECUTADO EM AMBIENTE REAL`

| ID | Perfil | Teste | Comando (onde executar) | Resultado esperado | Status | Evidência sanitizada |
|---|---|---|---|---|---|---|
| CON-01 | Servidor | Serviço e prefixo `/24` | **[SERVIDOR]** `bash scripts/health-check.sh` | `[OK]` serviço ativo, `/24`, `proto kernel`, `ip_forward=1` | `PENDENTE` | — |
| CON-02 | `CLIENT_LAN` | Handshake estabelecido | **[SERVIDOR]** `wg show wg0 \| sed -E 's/^([[:space:]]*(peer\|public key\|private key\|preshared key):).*/\1 [REDIGIDO]/I'` | `latest handshake` recente (< 3 min) | `PENDENTE` | — |
| CON-03 | `CLIENT_LAN` | Ping no servidor VPN | **[CLIENTE]** `ping -c 3 <VPN_GATEWAY>` | `0% packet loss` | `PENDENTE` | — |
| CON-04 | `CLIENT_LAN` | Ping em host da LAN | **[CLIENTE]** `ping -c 3 <LAN_HOST_IP>` | `0% packet loss` | `PENDENTE` | — |
| CON-05 | `CLIENT_LAN` | Serviço TCP na LAN (ex.: SSH/HTTP) | **[CLIENTE]** `nc -zv <LAN_HOST_IP> <PORTA_TCP>` | Conexão TCP bem-sucedida através do túnel UDP | `PENDENTE` | — |
| CON-06 | `CLIENT_LAN` | Comunicação com outro peer `CLIENT_LAN` | **[CLIENTE]** `ping -c 3 <OUTRO_CLIENT_LAN_IP>` | `0% packet loss` | `PENDENTE` | — |
| CON-07 | `CLIENT_GATEWAY` | Handshake estabelecido | **[SERVIDOR]** `wg show wg0` (redigido) | `latest handshake` recente | `PENDENTE` | — |
| CON-08 | `CLIENT_GATEWAY` | Saída de Internet | **[CLIENTE]** `curl -4 -s https://ifconfig.me` *(ou endpoint público equivalente)* | Retorna o **IP público do servidor VPN** | `PENDENTE` | — |
| CON-09 | `CLIENT_GATEWAY` | Resolução DNS pelo túnel | **[CLIENTE]** `dig example.com` *(ou teste DNS no navegador)* | Resolução normal; teste de *DNS leak* aponta apenas para o DNS configurado | `PENDENTE` | — |
| CON-10 | `CLIENT_GATEWAY` | Avaliação IPv6 | **[CLIENTE]** `curl -6 -m 5 https://ifconfig.me` *(e teste em rede dual-stack)* | Não vaza IPv6 real do cliente | `PENDENTE` | — |
| CON-11 | Ambos | Desconexão e reconexão | **[CLIENTE]** desligar e religar o túnel | Handshake e conectividade restabelecidos | `PENDENTE` | — |
| CON-12 | Ambos | Persistência após restart/reboot | **[SERVIDOR]** `systemctl restart wg-quick@wg0` (+ reboot) | `wg0` retorna com `/24` e regras `nftables` ativas | `PENDENTE` | — |
