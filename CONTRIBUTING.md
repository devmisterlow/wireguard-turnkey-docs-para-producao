# Guia de Contribuição — GitLab Flow

Este projeto adota **GitLab Flow** como metodologia de desenvolvimento e revisão (mesmo quando hospedado no GitHub).

## Estrutura de branches

| Branch | Finalidade |
|---|---|
| `main` | Versão estável, revisada e pronta para tag/publicação. Nunca faça commits diretos de trabalho em andamento. |
| `feature/*` | Novas funcionalidades ou blocos completos de documentação/diagramas (ex.: `feature/lan-access-profile`, `feature/plantuml-diagrams`). |
| `bugfix/*` | Correções não urgentes (ex.: `bugfix/wg-subnet-prefix-guide`). |
| `hotfix/*` | Correções críticas em versão publicada/tagueada. |
| `release/*` | Preparação e estabilização de uma versão (ex.: `release/v0.1.0`). |

## Conventional Commits

Formato: `<tipo>(<escopo opcional>): <descrição objetiva no imperativo>`

Tipos adotados:
- `feat`: nova funcionalidade, perfil ou script.
- `fix`: correção de erro técnico ou documentação incorreta.
- `docs`: documentação em Markdown ou diagramas PlantUML.
- `test`: planos, matrizes e critérios de teste.
- `security`: sanitização, hardening, revisão de permissões ou `.gitignore`.
- `chore`: manutenção geral, licença, estrutura.

Exemplos:
- `feat: add LAN access VPN profile example`
- `feat: add isolated gateway VPN profile and nftables policy`
- `docs: document TurnKey Linux WireGuard prefix /32 to /24 fix`
- `test: add acceptance matrix for split-tunnel and full-tunnel`
- `security: sanitize configuration examples and add strict gitignore`

## Checklist obrigatório antes de abrir Pull Request / Merge Request

1. Nenhuma chave privada, chave pública, *preshared key* ou senha foi incluída.
2. Nenhum endereço IP real, nome de host interno ou credencial aparece nos arquivos.
3. Scripts shell passam em `bash -n`.
4. Arquivos `.puml` começam com `@startuml` e terminam com `@enduml` e são coerentes com a arquitetura documentada.
5. `CHANGELOG.md` atualizado para mudanças relevantes.
6. Resultados de testes não foram inventados — itens ainda pendentes em ambiente real estão marcados explicitamente como `PENDENTE`.

## Tags semânticas e publicação

- `v0.1.0-rc1`: documentação, exemplos sanitizados, scripts e diagramas completos antes da validação no servidor real.
- `v1.0.0`: somente após todos os critérios de aceitação em [tests/acceptance.md](tests/acceptance.md) e o checklist de [docs/15-producao.md](docs/15-producao.md) serem validados com evidência real.
- **Nunca** execute `git push` para repositório remoto sem autorização expressa do responsável pelo projeto.
