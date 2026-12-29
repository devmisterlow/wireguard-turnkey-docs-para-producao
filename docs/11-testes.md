# 11 — Plano e Evidências de Testes (Fase 5)

> **Regra obrigatória:** nenhum teste é marcado como aprovado sem evidência real. Todos os itens abaixo começam como `PENDENTE` até a execução no ambiente alvo.

## Sequência de execução recomendada

1. Validar sintaxe e permissões no servidor com `scripts/validate-config.sh` e `scripts/health-check.sh`.
2. Ativar `CLIENT_LAN` no dispositivo de teste → executar [`tests/connectivity.md`](../tests/connectivity.md) e [`tests/routing.md`](../tests/routing.md).
3. Desativar `CLIENT_LAN` no mesmo dispositivo (ou usar um 2º dispositivo para teste **simultâneo**).
4. Ativar `CLIENT_GATEWAY` → executar [`tests/connectivity.md`](../tests/connectivity.md), [`tests/routing.md`](../tests/routing.md) e [`tests/firewall.md`](../tests/firewall.md).
5. Validar `CLIENT_LAN` e `CLIENT_GATEWAY` **ativos simultaneamente** em dois peers distintos.
6. Testar desconexão/reconexão e reinicialização do serviço (`systemctl restart wg-quick@wg0`) + reboot planejado.
7. Preencher [`tests/acceptance.md`](../tests/acceptance.md).

## Matriz resumida de status

| Categoria | Arquivo detalhado | Status atual |
|---|---|---|
| Conectividade, handshake, TCP da LAN, DNS e IPv6 | [`tests/connectivity.md`](../tests/connectivity.md) | `PENDENTE` |
| Roteamento, `/24` vs `/32`, *Split-Tunnel* vs *Full-Tunnel* | [`tests/routing.md`](../tests/routing.md) | `PENDENTE` |
| Firewall, isolamento bidirecional, bloqueio admin, contadores `nft` | [`tests/firewall.md`](../tests/firewall.md) | `PENDENTE` |
| Critérios finais de aceitação | [`tests/acceptance.md`](../tests/acceptance.md) | `PENDENTE` |

## Formato obrigatório de registro de cada teste

| Campo | Descrição |
|---|---|
| Comando utilizado | Comando exato (sem chaves/senhas) |
| Resultado esperado | Critério objetivo de sucesso |
| Resultado obtido | Saída real observada |
| Evidência | Trecho sanitizado (com `[REDIGIDO]` para chaves) |
| Diagnóstico / Correção / Novo resultado | Preencher se reprovar |
