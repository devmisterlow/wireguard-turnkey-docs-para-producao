# Template de Registro de Incidentes e Erros

> **Regra de sanitização:** nunca inclua chaves privadas, chaves públicas, *preshared keys*, senhas ou endereços IP reais ao versionar um incidente neste repositório.

## Metadados

| Campo | Preenchimento |
|---|---|
| **ID do incidente** | `INC-AAAA-MM-DD-01` |
| **Data / Hora** | `AAAA-MM-DD HH:MM (fuso)` |
| **Ambiente / Componente** | `wg-server.example` / `CLIENT_LAN` / `CLIENT_GATEWAY` / `nftables` / `DNS` |
| **Severidade** | `Baixa` / `Média` / `Alta` / `Crítica` |
| **Status** | `Aberto` / `Em investigação` / `Corrigido (aguardando validação)` / `Resolvido` |

## 1. Sintoma
Descreva exatamente o comportamento observado (ex.: *"interface `wg0` exibindo prefixo `/32` em vez de `/24`"* ou *"handshake ausente"*).

## 2. Contexto
O que mudou recentemente? Qual perfil estava ativo? Qual SO/versão do servidor e do cliente?

## 3. Causa provável (e causa raiz confirmada)
- **Hipótese inicial:** ...
- **Causa raiz comprovada:** *(marcar como "não confirmada" se ainda estiver sob investigação)*

## 4. Diagnóstico e comandos executados
| Ambiente | Comando (sanitizado) | Resultado esperado | Resultado obtido |
|---|---|---|---|
| Servidor | `...` | `...` | `...` |

## 5. Evidência sanitizada
```text
Cole aqui somente saídas com chaves/senhas substituídas por [REDIGIDO].
```

## 6. Correção aplicada
Descreva a menor alteração segura feita e o backup criado antes dela.

## 7. Como reverter (Rollback)
```bash
# Comandos exatos para desfazer a correção
```

## 8. Validação posterior
- [ ] Problema não reproduz mais após o ajuste.
- [ ] Persistência validada após reinicialização do serviço (`systemctl restart wg-quick@wg0`).
- [ ] Testes de regressão dos dois modelos (`CLIENT_LAN` e `CLIENT_GATEWAY`) aprovados.

## 9. Ação preventiva
O que atualizar em `docs/`, `scripts/` ou `tests/` para evitar recorrência?
