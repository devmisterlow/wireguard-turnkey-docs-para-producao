# Testes de Roteamento

> **Status geral:** `PENDENTE — NÃO EXECUTADO EM AMBIENTE REAL`

| ID | Perfil | Teste | Comando (onde executar) | Resultado esperado | Status | Evidência sanitizada |
|---|---|---|---|---|---|---|
| ROT-01 | Servidor | Prefixo `/24` na interface `wg0` | **[SERVIDOR]** `ip -4 addr show dev wg0` | `inet <VPN_GATEWAY>/24 scope global wg0` | `PENDENTE` | — |
| ROT-02 | Servidor | Rota de sub-rede `proto kernel` | **[SERVIDOR]** `ip route show dev wg0` | `<VPN_SUBNET> dev wg0 proto kernel scope link src <VPN_GATEWAY>` + `/32` dos peers | `PENDENTE` | — |
| ROT-03 | `CLIENT_LAN` | *Split-Tunnel* ativo | **[CLIENTE]** `ip route show` (Linux) / *AllowedIPs* (Android) | Somente `LAN_SUBNET` e `CLIENT_LAN_POOL` apontam para a VPN; `default` permanece na conexão original | `PENDENTE` | — |
| ROT-04 | `CLIENT_LAN` | IP de saída para Internet | **[CLIENTE]** `curl -4 -s https://ifconfig.me` (fora da rede do servidor) | Retorna o IP **original do cliente** (NÃO o do servidor) | `PENDENTE` | — |
| ROT-05 | `CLIENT_GATEWAY` | *Full-Tunnel* ativo | **[CLIENTE]** `ip route get 1.1.1.1` (Linux) / *AllowedIPs* (Android) | Rota sai pela interface WireGuard (`0.0.0.0/0`) | `PENDENTE` | — |
| ROT-06 | `CLIENT_LAN` | Bidirecional LAN → VPN *(se rota estática adotada)* | **[HOST LAN]** `ping -c 3 <CLIENT_LAN_IP>` | `0% packet loss` (com rota estática no `LAN_ROUTER`) | `PENDENTE` | — |
| ROT-07 | Servidor | Ausência de conflito de sub-redes | **[SERVIDOR]** `ip route show` | `VPN_SUBNET`, `LAN_SUBNET` e redes Docker disjuntas | `PENDENTE` | — |
