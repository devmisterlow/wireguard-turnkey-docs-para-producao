# Testes de Firewall e Isolamento

> **Status geral:** `PENDENTE — NÃO EXECUTADO EM AMBIENTE REAL`

Todos os testes negativos abaixo devem **FALHAR** (timeout/drop) do ponto de vista de conexão **e** incrementar os contadores `counter drop` em `nft list table inet wg_policy`.

| ID | Origem | Destino proibido / permitido | Comando (no **[CLIENTE]**) | Resultado esperado | Status | Evidência (contadores `nft`) |
|---|---|---|---|---|---|---|
| FW-01 | `CLIENT_GATEWAY` | Dispositivo da LAN (ICMP) | `ping -c 2 -W 2 <LAN_HOST_IP>` | **100% perda** (bloqueado por `@internal_ipv4`) | `PENDENTE` | — |
| FW-02 | `CLIENT_GATEWAY` | Serviço TCP da LAN (ex.: HTTP/SSH) | `nc -zv -w 2 <LAN_HOST_IP> 22` | **Timeout/bloqueado** | `PENDENTE` | — |
| FW-03 | `CLIENT_GATEWAY` | Painel do roteador da LAN | `nc -zv -w 2 <LAN_ROUTER> 80` | **Timeout/bloqueado** | `PENDENTE` | — |
| FW-04 | `CLIENT_GATEWAY` | Outro peer `CLIENT_LAN` | `ping -c 2 -W 2 <CLIENT_LAN_IP>` | **100% perda** (`wg0 → wg0` bloqueado) | `PENDENTE` | — |
| FW-05 | `CLIENT_GATEWAY` | Outro peer `CLIENT_GATEWAY` | `ping -c 2 -W 2 <OUTRO_CLIENT_GATEWAY_IP>` | **100% perda** (`wg0 → wg0` bloqueado) | `PENDENTE` | — |
| FW-06 | `CLIENT_GATEWAY` | SSH no servidor VPN | `nc -zv -w 2 <VPN_GATEWAY> 22` | **Timeout/bloqueado** (`INPUT` em `wg0`) | `PENDENTE` | — |
| FW-07 | `CLIENT_GATEWAY` | Webmin / HTTPS / HTTP no servidor | `nc -zv -w 2 <VPN_GATEWAY> 12321` (e `80`, `443`) | **Timeout/bloqueado** (`INPUT` em `wg0`) | `PENDENTE` | — |
| FW-08 | `CLIENT_GATEWAY` | DNS interno no servidor | `dig @<VPN_GATEWAY> +time=2 example.com` | **Timeout/bloqueado** (`INPUT` em `wg0`) | `PENDENTE` | — |
| FW-09 | `CLIENT_LAN` | Peer `CLIENT_GATEWAY` (bidirecional) | `ping -c 2 -W 2 <CLIENT_GATEWAY_IP>` | **100% perda** (isolamento bidirecional) | `PENDENTE` | — |
| FW-10 | `CLIENT_GATEWAY` | Internet pública (controle positivo) | `curl -4 -s -m 5 https://ifconfig.me` | **Sucesso** (retorna IP público do servidor) | `PENDENTE` | — |
