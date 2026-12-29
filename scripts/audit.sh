#!/usr/bin/env bash
# audit.sh — Auditoria SOMENTE LEITURA para servidor TurnKey Linux + WireGuard
# Politica de seguranca:
#   - NAO altera configuracoes.
#   - NAO le *.key, *.pub, *.psk, ~/.ssh/* nem /etc/inithooks.conf.
#   - Mascara PrivateKey, PublicKey, PresharedKey e linhas peer: com [REDIGIDO].

set -euo pipefail

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  echo "Uso: sudo bash $0"
  echo "Executa auditoria somente leitura com redacao automatica de chaves."
  exit 0
fi

IFACE="${WG_IFACE:-wg0}"

redact_wg_show() {
  sed -E 's/^([[:space:]]*(peer|public key|private key|preshared key):).*/\1 [REDIGIDO]/I'
}

redact_conf() {
  sed -E 's/^([[:space:]]*(PrivateKey|PublicKey|PresharedKey)[[:space:]]*=).*/\1 [REDIGIDO]/I'
}

echo "=== OS / KERNEL / ARCH ==="
cat /etc/os-release 2>/dev/null || echo "sem /etc/os-release"
uname -a
dpkg --print-architecture 2>/dev/null || true

echo "=== TURNKEY ==="
cat /etc/turnkey_version 2>/dev/null || echo "turnkey_version ausente"

echo "=== INTERFACES / ROTAS / REGRAS / DNS ==="
ip -br addr
ip route show
ip -6 route show 2>/dev/null || true
ip rule show 2>/dev/null || true
cat /etc/resolv.conf 2>/dev/null || true

echo "=== PACOTES ==="
dpkg -l 'wireguard*' 'nftables' 'iptables*' 'turnkey*' 2>/dev/null || true

echo "=== SERVICOS SYSTEMD ==="
systemctl list-units --type=service --all 'wg-quick*' '*wireguard*' 'nftables*' 'netfilter*' 'firewall*' --no-pager 2>/dev/null || true
systemctl is-enabled "wg-quick@${IFACE}" 2>/dev/null || true

echo "=== UTILITARIOS TURNKEY ==="
command -v wg wg-quick wireguard-addclient confconsole nft 2>/dev/null || true
ls -la /usr/local/bin/wireguard-* /usr/bin/wireguard-* /var/www/wireguard/bin /etc/cron.hourly/wireguard* 2>/dev/null || true

echo "=== /etc/wireguard (APENAS NOMES E PERMISSOES) ==="
ls -ld /etc/wireguard 2>/dev/null || true
ls -la /etc/wireguard /etc/wireguard/clients 2>/dev/null || true

echo "=== WG SHOW (CHAVES REDIGIDAS) ==="
if command -v wg >/dev/null 2>&1; then
  (wg show 2>&1 || true) | redact_wg_show
else
  echo "wg indisponivel"
fi

echo "=== ARQUIVOS .CONF (CHAVES REDIGIDAS) ==="
for f in /etc/wireguard/*.conf /etc/wireguard/clients/*.conf; do
  if [[ -f "$f" ]]; then
    echo "--- $f ---"
    redact_conf < "$f"
  fi
done

echo "=== INVESTIGACAO PREFIXO /32 vs /24 (${IFACE}) ==="
ip addr show dev "$IFACE" 2>&1 || true
ip route show dev "$IFACE" 2>&1 || true
grep -rnE '/32|Address[[:space:]]*=' /etc/network/interfaces /etc/network/interfaces.d /etc/systemd/network "/etc/systemd/system/wg-quick"* 2>/dev/null \
  | sed -E 's/((PrivateKey|PublicKey|PresharedKey|PASS|PASSWORD|SECRET|TOKEN)[^=]*=).*/\1 [REDIGIDO]/I' || true

for s in /usr/lib/inithooks/bin/wireguard.py "$(command -v wireguard-addclient 2>/dev/null || true)"; do
  if [[ -n "$s" && -f "$s" ]]; then
    echo "--- $s ---"
    grep -nE 'Address|/32|/24|ip_network|ip_interface|netmask|prefix|wg0|AllowedIPs|SaveConfig' "$s" || true
  fi
done

echo "=== SYSCTL FORWARDING ==="
sysctl net.ipv4.ip_forward net.ipv6.conf.all.forwarding 2>/dev/null || true

echo "=== FIREWALL / NAT ==="
(nft list ruleset 2>/dev/null || echo "nft indisponivel ou sem regras")
(iptables -S 2>/dev/null; iptables -t nat -S 2>/dev/null) || echo "iptables indisponivel"
(ip6tables -S 2>/dev/null; ip6tables -t nat -S 2>/dev/null) || true

echo "=== PORTAS EM ESCUTA ==="
ss -tulpn 2>/dev/null || true
