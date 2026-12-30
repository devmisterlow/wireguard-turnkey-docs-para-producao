# Diagramas PlantUML (Código-fonte + Imagens Renderizadas)

Todos os diagramas estão disponíveis em **código-fonte `.puml`** (editáveis e versionáveis) e em **imagem renderizada `.png`** (visualização direta no GitHub).

## 1. Arquitetura

![Arquitetura WireGuard TurnKey Linux](architecture/vpn-architecture.png)

Fonte: [`architecture/vpn-architecture.puml`](architecture/vpn-architecture.puml)

## 2. Diagrama de Classes

![Diagrama de Classes WireGuard](class/wireguard-domain.png)

Fonte: [`class/wireguard-domain.puml`](class/wireguard-domain.puml)

## 3. Diagrama de Casos de Uso

![Diagrama de Casos de Uso](use-case/wireguard-use-cases.png)

Fonte: [`use-case/wireguard-use-cases.puml`](use-case/wireguard-use-cases.puml)

## 4. Diagramas de Sequência

### 4.1 Cadastro de Cliente
![Cadastro de Cliente](sequence/01-cadastro-cliente.png)

### 4.2 Geração Segura de Chaves
![Geração de Chaves](sequence/02-geracao-chaves.png)

### 4.3 Estabelecimento do Handshake
![Estabelecimento do Handshake](sequence/03-estabelecimento-handshake.png)

### 4.4 Conexão VPN com Acesso à LAN (`CLIENT_LAN`)
![Conexão VPN Acesso à LAN](sequence/04-conexao-vpn-acesso-lan.png)

### 4.5 Conexão VPN em Modo Gateway (`CLIENT_GATEWAY`)
![Conexão VPN Modo Gateway](sequence/05-conexao-vpn-modo-gateway.png)

### 4.6 Comunicação TCP da LAN através do Túnel UDP
![Comunicação TCP via Túnel UDP](sequence/06-comunicacao-cliente-vpn-dispositivo-lan.png)

### 4.7 Desconexão, Roaming e Reconexão
![Desconexão e Reconexão](sequence/07-desconexao-e-reconexao.png)

### 4.8 Diagnóstico de Falha de Conexão
![Diagnóstico de Falha](sequence/08-diagnostico-falha-conexao.png)
