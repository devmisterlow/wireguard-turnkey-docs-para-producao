# Changelog

Todas as mudanças relevantes deste projeto são documentadas aqui seguindo [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/) e [Semantic Versioning](https://semver.org/lang/pt-BR/).

## [0.3.0-rc1] — 2026-12-29

### Adicionado
- **Capa profissional:** `assets/cover-wireguard-turnkey.jpg` embutida no `README.md`.
- **11 imagens PNG renderizadas** dos diagramas PlantUML (arquitetura, classes, casos de uso e 8 sequências) + galeria em `diagrams/README.md`.
- **Menu interativo completo:** `scripts/wireguard-menu.sh` (12 opções organizadas por seção com títulos, cores, legendas, alocação segura por pool `/25` sem `.0`, `syncconf` sem queda, backup automático, ajuste de MTU, QR/exportação, firewall e auditoria redigida).
- **Automação GitHub:** `.github/workflows/ci.yml` (sintaxe Bash, `validate-config.sh`, verificação de `.puml` + `.png` e varredura anti-segredos) e `.github/PULL_REQUEST_TEMPLATE.md`.

### Alterado
- `README.md` atualizado com capa, status `v0.3.0-rc1`, galeria de diagramas e referência ao menu interativo.
- `docs/05-instalacao.md`: guia sanitizado de *port-forward* UDP no roteador (ex.: OpenWrt), reserva DHCP, CGNAT e MTU PPPoE (`1412`).
- `docs/06-configuracao-servidor.md`: link direto para `INC-2026-12-29-01` e `wireguard-menu.sh`.
- `docs/10-firewall-e-nat.md`: seção dedicada ao `iptables v1.8.11 (legacy)` nativo do TurnKey `19.1.1`.
- `diagrams/architecture/vpn-architecture.puml` e `diagrams/class/wireguard-domain.puml` atualizados para `nftables / iptables legacy` e `MTU 1420`.
- `.gitignore` ajustado para versionar `assets/*` e `diagrams/**/*.png`.

## [0.2.0-rc1] — 2026-12-29

> **Status:** Configuração aplicada e validada no servidor TurnKey Linux 19.1.1 (`validate-config.sh` + restart idempotente). **Aguardando apenas testes end-to-end no dispositivo cliente** para classificação de produção (`v1.0.0`).

### Corrigido / Adicionado
- Registrado incidente sanitizado `logs/INC-2026-12-29-01-turnkey-addclient-network-address.md` documentando causa raiz real no `wireguard-addclient` do TurnKey 19.1.1 (alocação `.0/32`, `Address` sem máscara, `AllowedIPs` separado por espaço, `DNS` duplicado 4x, `MTU 1820` → `1420` e firewall `iptables legacy` amplo).
- Adicionado exemplo sanitizado `configs/examples/wg0-firewall-iptables.sh.example` compatível com `iptables v1.8.11 (legacy)` nativo do TurnKey 19.1.1.
- Atualizado `scripts/health-check.sh` para reconhecer tanto `nftables inet wg_policy` quanto `iptables` (`WG_INPUT`, `WG_FORWARD`, `WG_NAT`).
- Atualizado status sanitizado em `docs/03-auditoria-inicial.md`.

## [0.1.0-rc1] — 2026-12-29

> **Status:** Release Candidate de documentação e artefatos. **Ainda não classificado como pronto para produção** — aguarda execução real da auditoria interna, correção persistente `/32` → `/24` no servidor alvo e validação com evidências no dispositivo cliente.

### Adicionado
- Estrutura completa do repositório `wireguard-turnkey-docs-para-producao` conforme GitLab Flow.
- Documentação técnica `docs/01-visao-geral.md` até `docs/15-producao.md` cobrindo:
  - Modelo 1 (`CLIENT_LAN`, *Split-Tunnel* para LAN + servidor autorizado + peers `CLIENT_LAN`).
  - Modelo 2 (`CLIENT_GATEWAY`, *Full-Tunnel* `0.0.0.0/0` com NAT WAN e isolamento total da LAN, RFC1918, outros peers e serviços administrativos do servidor).
  - Análise e procedimento seguro de correção da divergência `VPN_GATEWAY/32` → `VPN_GATEWAY/24` no TurnKey Linux WireGuard.
  - Avaliação técnica de DNS, IPv6, transporte UDP vs TCP interno, backup/reversão e revisão de segurança.
- Exemplos sanitizados em `configs/examples/`: `server.conf.example`, `client-lan.conf.example`, `client-gateway.conf.example`, `nftables-wg-policy.conf.example`.
- Scripts de apoio sem exposição de segredos em `scripts/`: `audit.sh`, `validate-config.sh`, `backup.sh`, `health-check.sh`.
- Planos de teste em `tests/`: `connectivity.md`, `routing.md`, `firewall.md`, `acceptance.md`.
- Template de incidentes em `logs/incident-template.md`.
- Diagramas PlantUML independentes em `diagrams/`: arquitetura, classes (11 classes + interfaces + enums), casos de uso e 8 diagramas de sequência.

### Segurança
- `.gitignore` restritivo bloqueando `*.key`, `*.pub`, `*.conf` reais, backups e dumps de auditoria.
- Sanitização integral com placeholders fictícios (`wg-server.example`, `SERVER_LAN_IP`, `VPN_GATEWAY`, `LAN_SUBNET`, `VPN_SUBNET`, `10.200.0.0/24`, `172.30.10.0/24`, `203.0.113.10`).
- Todos os scripts de auditoria/validação/saúde aplicam redação automática de chaves públicas, privadas e *preshared*.
