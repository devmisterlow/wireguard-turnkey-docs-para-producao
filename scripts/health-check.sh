#!/usr/bin/env bash
# health-check.sh — Verificacao rapida de saude da VPN WireGuard (sem expor chaves)

set -euo pipefail

IFACE="${WG_IFACE:-wg0}"
FAILURES=0

usage() {
  echo "Uso: sudo bash $0 [interface]"
  echo "Interface padrao: wg0 (ou variavel WG_IFACE)."
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi
if [[ -n "${1:-}" ]]; then
  IFACE="$1"
fi

ok()   { echo "[OK]   $*"; }
warn() { echo "[AVISO] $*"; }
fail() { echo "[ERRO] $*"; FAILURES=$((FAILURES + 1)); }

# 1. Servico systemd
if systemctl is-active --quiet "wg-quick@${IFACE}"; then
  ok "wg-quick@${IFACE} ativo"
else
  fail "wg-quick@${IFACE} NAO esta ativo"
fi

if systemctl is-enabled --quiet "wg-quick@${IFACE}" 2>/dev/null; then
  ok "wg-quick@${IFACE} habilitado no boot"
else
  warn "wg-quick@${IFACE} NAO esta habilitado no boot"
fi

# 2. Prefixo /24 vs /32 na interface
ADDR_OUT="$(ip -4 addr show dev "$IFACE" 2>/dev/null || true)"
if [[ -z "$ADDR_OUT" ]]; then
  fail "Interface ${IFACE} ausente ou sem endereco IPv4"
elif echo "$ADDR_OUT" | grep -qE 'inet [0-9.]+/24 '; then
  ok "Interface ${IFACE} com prefixo /24"
elif echo "$ADDR_OUT" | grep -qE 'inet [0-9.]+/32 '; then
  fail "Interface ${IFACE} ainda esta com prefixo /32 (esperado /24)"
else
  warn "Prefixo IPv4 em ${IFACE} diferente de /24; verifique manualmente"
fi

# 3. Rota conectada proto kernel
if ip route show dev "$IFACE" 2>/dev/null | grep -q 'proto kernel'; then
  ok "Rota conectada proto kernel presente em ${IFACE}"
else
  fail "Rota conectada proto kernel ausente em ${IFACE}"
fi

# 4. IP forwarding
FWD4="$(sysctl -n net.ipv4.ip_forward 2>/dev/null || echo 0)"
if [[ "$FWD4" == "1" ]]; then
  ok "net.ipv4.ip_forward = 1"
else
  fail "net.ipv4.ip_forward = ${FWD4} (esperado 1)"
fi

# 5. Firewall (nftables ou iptables legacy nativo do TurnKey 19.1.1)
if command -v nft >/dev/null 2>&1 && nft list table inet wg_policy >/dev/null 2>&1; then
  ok "Tabela nftables 'inet wg_policy' carregada"
elif command -v iptables >/dev/null 2>&1 && iptables -L WG_INPUT >/dev/null 2>&1 && iptables -L WG_FORWARD >/dev/null 2>&1 && iptables -t nat -L WG_NAT >/dev/null 2>&1; then
  ok "Chains iptables 'WG_INPUT', 'WG_FORWARD' e 'WG_NAT' carregadas"
else
  warn "Politica de firewall WireGuard (wg_policy ou WG_INPUT/WG_FORWARD/WG_NAT) nao encontrada"
fi

# 6. Permissoes
DIR_PERM="$(stat -c '%a' /etc/wireguard 2>/dev/null || echo '?')"
CONF_PERM="$(stat -c '%a' "/etc/wireguard/${IFACE}.conf" 2>/dev/null || echo '?')"
if [[ "$DIR_PERM" == "700" ]]; then
  ok "/etc/wireguard com permissao 700"
else
  warn "/etc/wireguard com permissao ${DIR_PERM} (recomendado 700)"
fi
if [[ "$CONF_PERM" == "600" ]]; then
  ok "/etc/wireguard/${IFACE}.conf com permissao 600"
else
  warn "/etc/wireguard/${IFACE}.conf com permissao ${CONF_PERM} (recomendado 600)"
fi

# 7. Handshakes e transferencia (chaves redigidas)
if command -v wg >/dev/null 2>&1; then
  echo "--- Resumo wg show ${IFACE} (chaves redigidas) ---"
  (wg show "$IFACE" 2>&1 || true) \
    | sed -E 's/^([[:space:]]*(peer|public key|private key|preshared key):).*/\1 [REDIGIDO]/I'
fi

if [[ "$FAILURES" -gt 0 ]]; then
  echo "RESULTADO: ${FAILURES} falha(s) critica(s)."
  exit 1
fi
echo "RESULTADO: verificacoes criticas aprovadas."
