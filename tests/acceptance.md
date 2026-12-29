# Critérios de Aceitação

> **Decisão atual:** `REPROVADO PARA PRODUÇÃO (PENDENTE DE EVIDÊNCIAS REAIS)`

| # | Critério obrigatório | Referência | Status |
|---|---|---|---|
| 1 | `CLIENT_LAN` acessa redes internas autorizadas (`LAN_SUBNET`), servidor (serviços autorizados) e peers `CLIENT_LAN`, mantendo navegação geral de Internet fora do túnel. | `CON-03..06`, `ROT-03..04` | `PENDENTE` |
| 2 | `CLIENT_GATEWAY` encaminha tráfego IPv4 de Internet pelo servidor VPN com NAT, sem acesso à LAN, RFC1918, peers VPN ou serviços administrativos internos do servidor. | `CON-08..09`, `FW-01..08`, `FW-10` | `PENDENTE` |
| 3 | Isolamento bidirecional entre os dois modelos comprovado por teste negativo (`CLIENT_LAN` também não alcança `CLIENT_GATEWAY`). | `FW-04`, `FW-09` | `PENDENTE` |
| 4 | Tratamento de DNS e IPv6 no `CLIENT_GATEWAY` validado contra vazamentos. | `CON-09..10` | `PENDENTE` |
| 5 | Endereçamento `wg0` corrigido de `/32` para `/24`, causa raiz documentada e persistência comprovada após restart e reboot. | `ROT-01..02`, `CON-12` | `PENDENTE` |
| 6 | Os dois perfis operam **simultaneamente** sem conflitos de rota, `AllowedIPs` ou firewall. | Teste simultâneo | `PENDENTE` |
| 7 | Backup protegido criado e procedimento de restauração/reversão validado. | `docs/14-backup-e-restauracao.md` | `PENDENTE` |
| 8 | Documentação, exemplos sanitizados, scripts, diagramas PlantUML e histórico GitLab Flow completos e sem credenciais/IPs reais. | `README.md`, `diagrams/`, `git log` | **OK (local)** |
