#!/usr/bin/env bash
# validate-config.sh — Valida estrutura, permissoes e CIDRs de um arquivo .conf WireGuard
# NUNCA imprime valores de PrivateKey, PublicKey ou PresharedKey.

set -euo pipefail

MODE="auto"
CONFIG_FILE=""

usage() {
  cat <<'EOF'
Uso: bash validate-config.sh [--mode auto|server|client-lan|client-gateway] <arquivo.conf>

Verificacoes realizadas (sem exibir chaves):
  - Permissoes de arquivo (alerta se diferente de 600 em arquivos reais)
  - Presenca de [Interface] e ao menos um [Peer]
  - Prefixo de Address (/24 recomendado no servidor; /32 recomendado em clientes)
  - Deteccao de SaveConfig = true no servidor
  - Sobreposicao de AllowedIPs entre peers (servidor)
  - Politica AllowedIPs/DNS para client-lan (split-tunnel) e client-gateway (full-tunnel)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --mode)
      MODE="${2:-}"
      shift 2
      ;;
    *)
      CONFIG_FILE="$1"
      shift
      ;;
  esac
done

if [[ -z "$CONFIG_FILE" || ! -f "$CONFIG_FILE" ]]; then
  echo "ERRO: informe um arquivo .conf existente." >&2
  usage >&2
  exit 2
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "ERRO: python3 e obrigatorio para validacao exata de prefixos CIDR." >&2
  exit 2
fi

python3 - "$CONFIG_FILE" "$MODE" <<'PY'
import ipaddress
import os
import stat
import sys

path = sys.argv[1]
mode = sys.argv[2]

if mode not in {"auto", "server", "client-lan", "client-gateway"}:
    print(f"ERRO: modo invalido '{mode}'.", file=sys.stderr)
    sys.exit(2)

errors = []
warnings = []

# Permissoes (aplica alerta estrito para arquivos que nao sao *.example)
st = os.stat(path)
perm = stat.S_IMODE(st.st_mode)
if not path.endswith(".example") and perm != 0o600:
    warnings.append(f"Permissao atual {oct(perm)}; recomendado 0o600 (chmod 600).")

# Parse manual seguro (suporta multiplos [Peer] sem vazar valores de chave)
sections = []
current_name = None
current_items = []

with open(path, "r", encoding="utf-8") as f:
    for lineno, raw in enumerate(f, start=1):
        line = raw.strip()
        if not line or line.startswith("#") or line.startswith(";"):
            continue
        if line.startswith("[") and line.endswith("]"):
            if current_name is not None:
                sections.append((current_name, current_items))
            current_name = line[1:-1].strip().lower()
            current_items = []
            continue
        if "=" in line and current_name is not None:
            k, v = line.split("=", 1)
            key = k.strip().lower()
            val = v.strip()
            # Descarta imediatamente valores criptograficos — guarda apenas booleano de presenca
            if key in {"privatekey", "publickey", "presharedkey"}:
                current_items.append((lineno, key, "<PRESENTE>" if val else ""))
            else:
                current_items.append((lineno, key, val))

if current_name is not None:
    sections.append((current_name, current_items))

interfaces = [items for name, items in sections if name == "interface"]
peers = [items for name, items in sections if name == "peer"]

if len(interfaces) != 1:
    errors.append(f"Esperado exatamente 1 bloco [Interface]; encontrado(s) {len(interfaces)}.")
if len(peers) < 1:
    warnings.append("Nenhum bloco [Peer] encontrado.")

iface = interfaces[0] if interfaces else []
iface_dict = {}
for lineno, key, val in iface:
    iface_dict.setdefault(key, []).append((lineno, val))

# Inferencia de modo se auto
if mode == "auto":
    if "listenport" in iface_dict or len(peers) > 1:
        mode = "server"
    else:
        all_allowed = []
        for p in peers:
            for _, k, v in p:
                if k == "allowedips":
                    all_allowed.extend(x.strip() for x in v.split(",") if x.strip())
        if "0.0.0.0/0" in all_allowed:
            mode = "client-gateway"
        else:
            mode = "client-lan"

print(f"Arquivo: {path}")
print(f"Modo validado: {mode}")

# Checar PrivateKey presente (sem exibir valor)
pk_entries = iface_dict.get("privatekey", [])
if not pk_entries or not pk_entries[0][1]:
    errors.append("PrivateKey ausente ou vazia em [Interface].")

# Checar Address
addr_entries = iface_dict.get("address", [])
if not addr_entries:
    errors.append("Address ausente em [Interface].")
else:
    for lineno, raw_addrs in addr_entries:
        for token in [x.strip() for x in raw_addrs.split(",") if x.strip()]:
            try:
                net_if = ipaddress.ip_interface(token)
            except ValueError:
                errors.append(f"Linha {lineno}: Address invalido '{token}'.")
                continue
            if mode == "server":
                if net_if.version == 4 and net_if.network.prefixlen == 32:
                    errors.append(
                        f"Linha {lineno}: servidor com prefixo /32 ({net_if.network.prefixlen}); "
                        "esperado prefixo de sub-rede (ex.: /24) conforme arquitetura."
                    )
            else:
                if net_if.version == 4 and net_if.network.prefixlen != 32:
                    warnings.append(
                        f"Linha {lineno}: cliente com prefixo /{net_if.network.prefixlen}; "
                        "normalmente clientes utilizam /32."
                    )

# SaveConfig no servidor
if mode == "server":
    for lineno, val in iface_dict.get("saveconfig", []):
        if val.lower() == "true":
            warnings.append(
                f"Linha {lineno}: SaveConfig = true pode sobrescrever edicoes manuais no wg-quick down."
            )
    if "listenport" not in iface_dict:
        warnings.append("ListenPort ausente em [Interface] no modo server.")

# DNS no gateway
if mode == "client-gateway" and "dns" not in iface_dict:
    warnings.append("DNS ausente em client-gateway; risco de vazamento DNS fora do tunel.")
if mode == "client-gateway":
    for lineno, raw_dns in iface_dict.get("dns", []):
        for token in [x.strip() for x in raw_dns.split(",") if x.strip()]:
            try:
                dns_ip = ipaddress.ip_address(token)
                if dns_ip.is_private or dns_ip.is_loopback or dns_ip.is_link_local:
                    errors.append(
                        f"Linha {lineno}: DNS privado/interno '{token}' em client-gateway "
                        "(bloqueado pelo isolamento ou risco de acesso interno)."
                    )
            except ValueError:
                warnings.append(f"Linha {lineno}: DNS '{token}' nao e IP valido (pode ser dominio).")

# Validar Peers e sobreposicao de AllowedIPs
seen_v4 = []
seen_v6 = []
for idx, p in enumerate(peers, start=1):
    p_dict = {}
    for lineno, k, v in p:
        p_dict.setdefault(k, []).append((lineno, v))
    pub = p_dict.get("publickey", [])
    if not pub or not pub[0][1]:
        errors.append(f"Peer #{idx}: PublicKey ausente ou vazia.")
    allowed_entries = p_dict.get("allowedips", [])
    if not allowed_entries:
        errors.append(f"Peer #{idx}: AllowedIPs ausente.")
        continue
    parsed = []
    for lineno, raw_a in allowed_entries:
        for token in [x.strip() for x in raw_a.split(",") if x.strip()]:
            try:
                net = ipaddress.ip_network(token, strict=False)
                parsed.append((lineno, net))
            except ValueError:
                errors.append(f"Peer #{idx} linha {lineno}: AllowedIPs invalido '{token}'.")
    if mode == "server":
        for lineno, net in parsed:
            pool = seen_v4 if net.version == 4 else seen_v6
            for other_idx, other_net in pool:
                if net.overlaps(other_net):
                    errors.append(
                        f"Peer #{idx} linha {lineno}: AllowedIPs {net} sobrepoe Peer #{other_idx} ({other_net})."
                    )
            pool.append((idx, net))
            if net.version == 4 and net.prefixlen != 32:
                warnings.append(
                    f"Peer #{idx} linha {lineno}: AllowedIPs {net} nao e /32 (verifique se e site-to-site)."
                )
    elif mode == "client-lan":
        for lineno, net in parsed:
            if net.version == 4 and net.prefixlen == 0:
                errors.append(f"client-lan linha {lineno}: AllowedIPs contem 0.0.0.0/0 (quebra Split-Tunnel).")
            if net.version == 6 and net.prefixlen == 0:
                errors.append(f"client-lan linha {lineno}: AllowedIPs contem ::/0 (quebra Split-Tunnel).")
    elif mode == "client-gateway":
        has_v4_default = any(n.version == 4 and n.prefixlen == 0 for _, n in parsed)
        has_v6_default = any(n.version == 6 and n.prefixlen == 0 for _, n in parsed)
        if not has_v4_default:
            errors.append("client-gateway: AllowedIPs deve incluir 0.0.0.0/0 para Full-Tunnel IPv4.")
        if not has_v6_default:
            warnings.append(
                "client-gateway: ::/0 ausente em AllowedIPs — avalie prevencao de vazamento IPv6 (docs/08)."
            )

for w in warnings:
    print(f"AVISO: {w}")
for e in errors:
    print(f"ERRO: {e}")

if errors:
    print(f"RESULTADO: REPROVADO ({len(errors)} erro(s), {len(warnings)} aviso(s)).")
    sys.exit(1)

print(f"RESULTADO: APROVADO ({len(warnings)} aviso(s)).")
PY
