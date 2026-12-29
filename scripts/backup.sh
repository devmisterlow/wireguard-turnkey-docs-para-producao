#!/usr/bin/env bash
# backup.sh — Backup protegido de configuracoes WireGuard, nftables e sysctl
# Politica de seguranca:
#   - Armazena somente em diretorio restrito (chmod 700), nunca no Git.
#   - Gera manifest SHA256SUMS para verificacao de integridade.

set -euo pipefail

DRY_RUN=0
DEST_BASE="/root/backup-wg"
WG_DIR="/etc/wireguard"

usage() {
  cat <<'EOF'
Uso: sudo bash backup.sh [--dry-run] [--dest <diretorio>] [--wg-dir <diretorio>]
  --dry-run   Apenas mostra as acoes sem gravar arquivos.
  --dest DIR  Diretorio base de destino (padrao: /root/backup-wg).
  --wg-dir D  Diretorio WireGuard de origem (padrao: /etc/wireguard).
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --dest) DEST_BASE="${2:-}"; shift 2 ;;
    --wg-dir) WG_DIR="${2:-}"; shift 2 ;;
    *) echo "ERRO: argumento desconhecido '$1'." >&2; usage >&2; exit 2 ;;
  esac
done

TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
TARGET="${DEST_BASE}/${TIMESTAMP}"

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "[DRY-RUN] Criaria diretorio protegido (700): ${TARGET}"
  echo "[DRY-RUN] Copiaria (cp -a): ${WG_DIR} -> ${TARGET}/wireguard"
  echo "[DRY-RUN] Salvaria snapshot nftables (se disponivel): ${TARGET}/nft-ruleset.txt"
  echo "[DRY-RUN] Copiaria (se existir): /etc/nftables.conf, /etc/nftables.d, /etc/sysctl.d/99-wireguard.conf"
  echo "[DRY-RUN] Geraria manifest SHA256SUMS com permissao 600"
  exit 0
fi

umask 077
install -d -m 700 "$DEST_BASE"
install -d -m 700 "$TARGET"

if [[ -d "$WG_DIR" ]]; then
  cp -a "$WG_DIR" "${TARGET}/wireguard"
else
  echo "AVISO: diretorio ${WG_DIR} nao encontrado."
fi

if [[ -f /etc/nftables.conf ]]; then
  cp -a /etc/nftables.conf "${TARGET}/nftables.conf"
fi
if [[ -d /etc/nftables.d ]]; then
  cp -a /etc/nftables.d "${TARGET}/nftables.d"
fi
if [[ -f /etc/sysctl.d/99-wireguard.conf ]]; then
  cp -a /etc/sysctl.d/99-wireguard.conf "${TARGET}/99-wireguard.conf"
fi
if command -v nft >/dev/null 2>&1; then
  nft list ruleset > "${TARGET}/nft-ruleset.txt" 2>/dev/null || true
fi

(
  cd "$TARGET"
  find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 -r sha256sum > SHA256SUMS
  chmod 600 SHA256SUMS
)

echo "Backup concluido com sucesso em: ${TARGET}"
echo "Verifique integridade com: (cd '${TARGET}' && sha256sum -c SHA256SUMS)"
