<p align="center">
  <img src="assets/cover-wireguard-turnkey.jpg" alt="WireGuard VPN TurnKey Linux — Split-Tunnel LAN e Full-Tunnel Gateway Isolado" width="100%">
</p>

# wireguard-turnkey-docs-para-producao

> **Autor:** `devmisterlow` (`lowlevelprogr@gmail.com`) · **Versão atual:** `v0.3.0-rc1`

Documentação técnica, exemplos sanitizados, scripts de apoio, **menu interativo completo**, matrizes de teste e diagramas PlantUML (código-fonte `.puml` **+ imagens `.png` renderizadas**) para implantação segura e reproduzível de **WireGuard VPN** em **TurnKey Linux (Debian)** com **dois modelos independentes operando simultaneamente**:

1. **Modelo 1 — `CLIENT_LAN` (*Split-Tunnel*):** acesso exclusivo à rede local (`LAN_SUBNET`), ao servidor VPN (serviços autorizados) e aos demais peers `CLIENT_LAN`. A Internet do cliente permanece fora do túnel.
2. **Modelo 2 — `CLIENT_GATEWAY` (*Full-Tunnel* isolado):** todo o tráfego IPv4 (`0.0.0.0/0`) sai pelo servidor WireGuard com NAT (*Masquerading*) pela interface WAN, com **bloqueio total** de acesso à `LAN_SUBNET`, a faixas privadas/RFC1918, a outros peers VPN e aos serviços administrativos internos do servidor.

> **Status do projeto:** `PREPARAÇÃO / SERVIDOR VALIDADO — AGUARDANDO TESTES END-TO-END NO CLIENTE (v0.3.0-rc1)`
>
> Conforme a política de engenharia deste repositório, a solução **não** está classificada como *pronta para produção* enquanto a auditoria interna, a correção real do prefixo `/32` → `/24` na interface `wg0` e os testes de conectividade, isolamento, DNS e IPv6 não forem executados e comprovados com evidências no ambiente alvo.

## Política de sanitização e segurança

- **Zero segredos:** nenhuma chave privada, chave pública, *preshared key*, senha ou endereço IP real do ambiente é armazenado neste repositório.
- Todos os exemplos utilizam identificadores fictícios (`wg-server.example`, `SERVER_LAN_IP`, `VPN_GATEWAY`, `LAN_SUBNET`, `VPN_SUBNET`, `CLIENT_LAN`, `CLIENT_GATEWAY`) e endereços reservados para documentação (`10.200.0.0/24`, `172.30.10.0/24`, `203.0.113.10` — RFC 5737).
- O arquivo [`.gitignore`](.gitignore) bloqueia `*.key`, `*.pub`, `*.conf` reais (permitindo apenas `*.conf.example`), backups e logs brutos de auditoria.

## Estrutura do repositório

```text
wireguard-turnkey-docs-para-producao/
├── README.md
├── LICENSE
├── .gitignore
├── CONTRIBUTING.md
├── CHANGELOG.md
├── docs/          # Guias 01 a 15 (arquitetura, operação, segurança e produção)
├── configs/       # Exemplos sanitizados (server, client-lan, client-gateway, nftables)
├── scripts/       # audit.sh, validate-config.sh, backup.sh, health-check.sh
├── tests/         # Roteiros e critérios de aceitação (conectividade, rotas, firewall)
├── diagrams/      # PlantUML: arquitetura, classes, casos de uso e 8 sequências
└── logs/          # Template de registro de incidentes e erros
```

## Roteiro rápido de leitura

1. [Visão Geral](docs/01-visao-geral.md) e [Arquitetura](docs/02-arquitetura.md)
2. [Auditoria Inicial](docs/03-auditoria-inicial.md) e [Requisitos](docs/04-requisitos.md)
3. [Instalação](docs/05-instalacao.md) e [Configuração do Servidor (inclui correção `/32` → `/24`)](docs/06-configuracao-servidor.md)
4. [Modelo 1 — VPN com Acesso à LAN](docs/07-vpn-acesso-lan.md)
5. [Modelo 2 — VPN em Modo Gateway de Saída](docs/08-vpn-gateway.md)
6. [Configuração de Clientes](docs/09-configuracao-clientes.md) e [Firewall e NAT](docs/10-firewall-e-nat.md)
7. [Testes](docs/11-testes.md), [Diagnósticos](docs/12-diagnosticos.md) e [Segurança](docs/13-seguranca.md)
8. [Backup e Restauração](docs/14-backup-e-restauracao.md) e [Checklist de Produção](docs/15-producao.md)

## Menu interativo de gerenciamento

No servidor, execute `sudo wireguard-menu` (ou `bash scripts/wireguard-menu.sh`) para abrir o painel com títulos, cores, legendas e **12 opções úteis** sem exibir chaves:

- **Gestão de clientes:** criar `CLIENT_LAN` (pool `.2–.126`), criar `CLIENT_GATEWAY` (pool `.129–.254`), listar status ao vivo, revogar com backup e `syncconf`, exportar / gerar QR Code temporário.
- **Operação e manutenção:** `health-check`, contadores do firewall (`iptables`/`nftables`), `syncconf`/restart, backup `SHA256SUMS`, ajuste de MTU (`1420` / `1412` PPPoE / `1380` móvel), diagnóstico rápido e auditoria redigida.

## Diagramas (código-fonte `.puml` + imagens `.png`)

![Arquitetura WireGuard TurnKey Linux](diagrams/architecture/vpn-architecture.png)

Veja todos os diagramas renderizados (classes, casos de uso e as 8 sequências) em [`diagrams/README.md`](diagrams/README.md).

## Referências oficiais

- WireGuard: <https://www.wireguard.com/> · Quick Start: <https://www.wireguard.com/quickstart/> · Protocolo: <https://www.wireguard.com/protocol/>
- Kernel Linux: <https://www.kernel.org/doc/>
- Debian: <https://www.debian.org/doc/> · Wiki WireGuard: <https://wiki.debian.org/WireGuard>
- TurnKey Linux: <https://www.turnkeylinux.org/docs>
- Git: <https://git-scm.com/doc>
- GitLab Flow: <https://docs.gitlab.com/topics/gitlab_flow/>
- PlantUML: <https://plantuml.com/>

## Metodologia de versionamento

Este repositório segue **GitLab Flow** (`main`, `feature/*`, `bugfix/*`, `hotfix/*`, `release/*`), **Conventional Commits** e tags semânticas. Consulte [CONTRIBUTING.md](CONTRIBUTING.md).

## Licença

Distribuído sob a licença MIT. Veja [LICENSE](LICENSE).
