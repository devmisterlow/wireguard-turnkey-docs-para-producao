#!/usr/bin/env bash
# ==============================================================================
# wireguard-menu.sh — Menu Interativo de Gerenciamento WireGuard (TurnKey Linux)
# Autor: devmisterlow <lowlevelprogr@gmail.com>
#
# Seguranca:
#   - Nao exibe PrivateKey, PublicKey, PresharedKey nem linhas peer:.
#   - Corrige as falhas do wireguard-addclient (TurnKey 19.1.1):
#       * NUNCA aloca o endereco de rede (.0) ou broadcast (.127/.255).
#       * Sempre grava Address com mascara /32 no cliente.
#       * Sempre separa AllowedIPs por virgula.
#       * Mantem SaveConfig = false e aplica mudancas via wg syncconf (sem queda).
# ==============================================================================

set -euo pipefail
umask 077

WG_IF="${WG_IFACE:-wg0}"
WG_DIR="/etc/wireguard"
WG_CONF="${WG_DIR}/${WG_IF}.conf"
CLIENTS_DIR="${WG_DIR}/clients"
CLIENTS_JSON="${WG_DIR}/clients.json"
DOMAIN_FILE="${WG_DIR}/domain.txt"
SERVER_PUB_FILE="${WG_DIR}/server.pub"
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Cores (desativadas automaticamente se nao houver TTY)
if [[ -t 1 ]]; then
  C_RESET='\033[0m'
  C_BOLD='\033[1m'
  C_DIM='\033[2m'
  C_CYAN='\033[36m'
  C_GREEN='\033[32m'
  C_YELLOW='\033[33m'
  C_RED='\033[31m'
  C_BLUE='\033[34m'
else
  C_RESET=''; C_BOLD=''; C_DIM=''; C_CYAN=''; C_GREEN=''; C_YELLOW=''; C_RED=''; C_BLUE=''
fi

usage() {
  cat <<'EOF'
Uso: sudo bash wireguard-menu.sh [opcao]

Opcoes de linha de comando:
  -h, --help          Exibe esta ajuda.
  --list-options      Lista as opcoes do menu sem abrir modo interativo.

Sem argumentos, inicia o menu interativo completo no terminal.
EOF
}

list_options() {
  cat <<'EOF'
1  Criar cliente Modelo 1 — CLIENT_LAN (Split-Tunnel)
2  Criar cliente Modelo 2 — CLIENT_GATEWAY (Full-Tunnel isolado)
3  Listar clientes cadastrados e status ao vivo (chaves redigidas)
4  Remover / revogar cliente (com backup e syncconf)
5  Exportar perfil / Gerar QR Code temporario ou instruções scp
6  Verificar saude da VPN (health-check)
7  Ver regras e contadores do Firewall (iptables / nftables)
8  Recarregar (syncconf) ou Reiniciar wg-quick@wg0
9  Fazer backup protegido (chmod 700 + SHA256SUMS)
10 Ajustar MTU dos perfis (1420 padrao / 1412 PPPoE / 1380 movel)
11 Diagnostico rapido (servico, portas, sysctl, rotas, logs)
12 Auditoria somente leitura (chaves redigidas)
0  Sair
EOF
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  --list-options) list_options; exit 0 ;;
  "") ;;
  *) echo "ERRO: argumento desconhecido '$1'." >&2; usage >&2; exit 2 ;;
esac

require_root() {
  if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    echo -e "${C_RED}[ERRO]${C_RESET} Execute como root (ou com sudo)." >&2
    exit 1
  fi
}

pause_enter() {
  echo ""
  read -r -p "Pressione ENTER para voltar ao menu... " _ || true
}

redact_wg() {
  sed -E 's/^([[:space:]]*(peer|public key|private key|preshared key):).*/\1 [REDIGIDO]/I'
}

get_server_info() {
  python3 - "$WG_CONF" "$DOMAIN_FILE" <<'PY'
import ipaddress, os, subprocess, sys

wg_conf, domain_file = sys.argv[1], sys.argv[2]
addr = "10.200.0.1/24"
port = "51820"
mtu = "1420"
if os.path.exists(wg_conf):
    sec = ""
    with open(wg_conf, "r", encoding="utf-8") as f:
        for raw in f:
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            if line.startswith("[") and line.endswith("]"):
                sec = line[1:-1].strip().lower()
            elif sec == "interface" and "=" in line:
                k, v = [x.strip() for x in line.split("=", 1)]
                kl = k.lower()
                if kl == "address":
                    addr = v.split(",")[0].strip()
                elif kl == "listenport":
                    port = v
                elif kl == "mtu":
                    mtu = v

net = ipaddress.ip_interface(addr).network
lan_pool = f"{net.network_address}/{net.prefixlen + 1}"
gw_start = ipaddress.ip_address(int(net.network_address) + (net.num_addresses // 2))
gw_pool = f"{gw_start}/{net.prefixlen + 1}"

endpoint = ""
if os.path.exists(domain_file):
    with open(domain_file, "r", encoding="utf-8") as f:
        endpoint = f.read().strip()

lan_if = ""
lan_net = ""
try:
    r = subprocess.check_output(["ip", "route", "show", "default"], text=True, stderr=subprocess.DEVNULL)
    parts = r.split()
    if "dev" in parts:
        lan_if = parts[parts.index("dev") + 1]
    if lan_if:
        r2 = subprocess.check_output(["ip", "-4", "route", "show", "dev", lan_if, "proto", "kernel"], text=True, stderr=subprocess.DEVNULL)
        for ln in r2.splitlines():
            tok = ln.split()[0]
            if "/" in tok:
                lan_net = tok
                break
        if not lan_net:
            r3 = subprocess.check_output(["ip", "-4", "route", "show", "dev", lan_if], text=True, stderr=subprocess.DEVNULL)
            for ln in r3.splitlines():
                tok = ln.split()[0]
                if "/" in tok and not tok.startswith("169.254."):
                    lan_net = tok
                    break
except Exception:
    pass

print(f"{addr}|{port}|{mtu}|{lan_pool}|{gw_pool}|{endpoint}|{lan_if}|{lan_net}")
PY
}

allocate_free_ip() {
  local pool_type="$1"  # lan | gw
  python3 - "$WG_CONF" "$pool_type" <<'PY'
import ipaddress, sys

wg_conf, pool_type = sys.argv[1], sys.argv[2]
server_addr = ""
taken = set()
sec = ""
with open(wg_conf, "r", encoding="utf-8") as f:
    for raw in f:
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            sec = line[1:-1].strip().lower()
        elif "=" in line:
            k, v = [x.strip() for x in line.split("=", 1)]
            if sec == "interface" and k.lower() == "address":
                server_addr = v.split(",")[0].strip()
                taken.add(ipaddress.ip_interface(server_addr).ip)
            elif sec == "peer" and k.lower() == "allowedips":
                for tok in v.split(","):
                    tok = tok.strip()
                    if tok:
                        try:
                            n = ipaddress.ip_network(tok, strict=False)
                            if n.version == 4 and n.prefixlen == 32:
                                taken.add(n.network_address)
                        except ValueError:
                            pass

net = ipaddress.ip_interface(server_addr).network
if net.prefixlen != 24:
    print("ERR:PREFIX_NOT_24", file=sys.stderr)
    sys.exit(2)

subnets = list(net.subnets(new_prefix=25))
target = subnets[0] if pool_type == "lan" else subnets[1]
for host in target.hosts():  # exclui automaticamente .0/.128 (rede) e .127/.255 (broadcast)!
    if host not in taken:
        print(str(host))
        sys.exit(0)
print("ERR:POOL_FULL", file=sys.stderr)
sys.exit(1)
PY
}

validate_client_name() {
  local name="$1"
  if [[ ! "$name" =~ ^[A-Za-z0-9_-]{1,32}$ ]]; then
    echo -e "${C_RED}[ERRO]${C_RESET} Nome invalido. Use apenas letras, numeros, '-' ou '_' (max. 32 caracteres)."
    return 1
  fi
  if [[ -f "${CLIENTS_DIR}/${name}.conf" ]]; then
    echo -e "${C_RED}[ERRO]${C_RESET} Ja existe um cliente chamado '${name}'."
    return 1
  fi
  return 0
}

do_backup() {
  local bkp_script=""
  if [[ -f "${SCRIPT_DIR}/backup.sh" ]]; then
    bkp_script="${SCRIPT_DIR}/backup.sh"
  fi
  if [[ -n "$bkp_script" ]]; then
    bash "$bkp_script"
  else
    local ts target
    ts="$(date +%Y%m%d-%H%M%S)"
    target="/root/backup-wg/${ts}"
    install -d -m 700 /root/backup-wg "$target"
    cp -a "$WG_DIR" "${target}/wireguard"
    if command -v iptables-save >/dev/null 2>&1; then iptables-save > "${target}/iptables.v4" || true; fi
    if command -v ip6tables-save >/dev/null 2>&1; then ip6tables-save > "${target}/iptables.v6" || true; fi
    if command -v nft >/dev/null 2>&1; then nft list ruleset > "${target}/nft-ruleset.txt" 2>/dev/null || true; fi
    (cd "$target" && find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 -r sha256sum > SHA256SUMS && chmod 600 SHA256SUMS)
    echo -e "${C_GREEN}[OK]${C_RESET} Backup criado em: ${target}"
  fi
}

create_client() {
  local pool_type="$1"  # lan | gw
  local info server_addr server_port default_mtu lan_pool gw_pool default_ep _lan_if default_lan_net
  info="$(get_server_info)"
  IFS='|' read -r server_addr server_port default_mtu lan_pool gw_pool default_ep _lan_if default_lan_net <<< "$info"

  echo ""
  if [[ "$pool_type" == "lan" ]]; then
    echo -e "${C_GREEN}${C_BOLD}=== NOVO CLIENTE: MODELO 1 — CLIENT_LAN (Split-Tunnel) ===${C_RESET}"
    echo -e "${C_DIM}Legenda: Acessa a rede local (LAN), o servidor autorizado e peers CLIENT_LAN."
    echo -e "         A navegacao geral de Internet permanece fora do tunel.${C_RESET}"
    echo -e "Pool disponivel: ${C_BOLD}${lan_pool}${C_RESET}  (isolado de ${gw_pool})"
  else
    echo -e "${C_YELLOW}${C_BOLD}=== NOVO CLIENTE: MODELO 2 — CLIENT_GATEWAY (Full-Tunnel isolado) ===${C_RESET}"
    echo -e "${C_DIM}Legenda: Encaminha TODA a Internet pelo servidor VPN (NAT WAN)."
    echo -e "         Bloqueado da LAN, RFC1918, outros peers e admin do servidor.${C_RESET}"
    echo -e "Pool disponivel: ${C_BOLD}${gw_pool}${C_RESET}"
  fi
  echo ""

  local cname
  read -r -p "Nome do cliente (ex.: CELULAR-LAN ou NOTEBOOK-GW): " cname
  validate_client_name "$cname" || { pause_enter; return; }

  local free_ip
  free_ip="$(allocate_free_ip "$pool_type")" || {
    echo -e "${C_RED}[ERRO]${C_RESET} Nao foi possivel alocar IP livre (verifique se wg0 esta em /24 e ha espaco no pool)."
    pause_enter; return
  }

  local endpoint
  read -r -p "Endpoint publico ou dominio [${default_ep:-obrigatorio}]: " endpoint
  endpoint="${endpoint:-$default_ep}"
  if [[ -z "$endpoint" ]]; then
    echo -e "${C_RED}[ERRO]${C_RESET} Endpoint nao pode ser vazio."
    pause_enter; return
  fi

  local mtu_val
  read -r -p "MTU (1420 padrao | 1412 PPPoE | 1380 movel) [${default_mtu}]: " mtu_val
  mtu_val="${mtu_val:-$default_mtu}"
  if [[ ! "$mtu_val" =~ ^[0-9]+$ ]] || (( mtu_val < 1280 || mtu_val > 1500 )); then
    echo -e "${C_RED}[ERRO]${C_RESET} MTU invalido (use entre 1280 e 1500)."
    pause_enter; return
  fi

  local use_psk
  read -r -p "Adicionar PresharedKey (reforco pos-quantico)? [s/N]: " use_psk

  local allowed_ips dns_line=""
  if [[ "$pool_type" == "lan" ]]; then
    local lan_net
    read -r -p "Sub-rede LAN autorizada [${default_lan_net:-ex: 172.30.10.0/24}]: " lan_net
    lan_net="${lan_net:-$default_lan_net}"
    if [[ -z "$lan_net" ]]; then
      echo -e "${C_RED}[ERRO]${C_RESET} Sub-rede LAN nao pode ser vazia."
      pause_enter; return
    fi
    allowed_ips="${lan_net}, ${lan_pool}"
  else
    local dns_val ipv6_cap
    read -r -p "DNS publico externo [1.1.1.1, 9.9.9.9]: " dns_val
    dns_val="${dns_val:-1.1.1.1, 9.9.9.9}"
    dns_line="DNS = ${dns_val}"
    read -r -p "Capturar IPv6 (::/0) para evitar vazamento dual-stack? [S/n]: " ipv6_cap
    if [[ "${ipv6_cap,,}" == "n" ]]; then
      allowed_ips="0.0.0.0/0"
    else
      allowed_ips="0.0.0.0/0, ::/0"
    fi
  fi

  echo ""
  echo -e "${C_CYAN}Resumo do novo cliente:${C_RESET}"
  echo "  Nome:       ${cname}"
  echo "  Modelo:     $( [[ "$pool_type" == "lan" ]] && echo "CLIENT_LAN (Split-Tunnel)" || echo "CLIENT_GATEWAY (Full-Tunnel isolado)" )"
  echo "  IP VPN:     ${free_ip}/32"
  echo "  Endpoint:   ${endpoint}:${server_port}"
  echo "  AllowedIPs: ${allowed_ips}"
  echo "  MTU:        ${mtu_val}"
  [[ -n "$dns_line" ]] && echo "  ${dns_line}"
  local confirm
  read -r -p "Confirmar criacao (backup automatico sera feito)? [s/N]: " confirm
  if [[ "${confirm,,}" != "s" ]]; then
    echo "Operacao cancelada."
    pause_enter; return
  fi

  do_backup >/dev/null
  install -d -m 700 "$CLIENTS_DIR"

  local c_priv c_pub c_psk="" s_pub
  c_priv="$(wg genkey)"
  c_pub="$(printf '%s' "$c_priv" | wg pubkey)"
  if [[ "${use_psk,,}" == "s" ]]; then
    c_psk="$(wg genpsk)"
  fi
  if [[ -f "$SERVER_PUB_FILE" ]]; then
    s_pub="$(tr -d '[:space:]' < "$SERVER_PUB_FILE")"
  else
    s_pub="$(wg show "$WG_IF" public-key)"
  fi

  # Atualizar wg0.conf (sem tocar em chaves existentes nem exibir valores)
  {
    echo ""
    echo "[Peer]"
    if [[ "$pool_type" == "lan" ]]; then
      echo "# ${cname} (Modelo 1: CLIENT_LAN - Split-Tunnel)"
    else
      echo "# ${cname} (Modelo 2: CLIENT_GATEWAY - Full-Tunnel isolado)"
    fi
    echo "PublicKey = ${c_pub}"
    [[ -n "$c_psk" ]] && echo "PresharedKey = ${c_psk}"
    echo "AllowedIPs = ${free_ip}/32"
  } >> "$WG_CONF"
  chmod 600 "$WG_CONF"

  # Gravar perfil do cliente
  local out_file="${CLIENTS_DIR}/${cname}.conf"
  {
    echo "[Interface]"
    echo "PrivateKey = ${c_priv}"
    echo "Address = ${free_ip}/32"
    echo "MTU = ${mtu_val}"
    [[ -n "$dns_line" ]] && echo "$dns_line"
    echo ""
    echo "[Peer]"
    echo "# wg-server"
    echo "PublicKey = ${s_pub}"
    [[ -n "$c_psk" ]] && echo "PresharedKey = ${c_psk}"
    echo "Endpoint = ${endpoint}:${server_port}"
    echo "AllowedIPs = ${allowed_ips}"
    echo "PersistentKeepalive = 25"
  } > "$out_file"
  chown root:root "$out_file"
  chmod 600 "$out_file"

  # Atualizar clients.json
  python3 - "$CLIENTS_JSON" "$cname" "$c_pub" <<'PYJ'
import json, os, sys
p, name, pub = sys.argv[1], sys.argv[2], sys.argv[3]
data = {}
if os.path.exists(p):
    with open(p, "r", encoding="utf-8") as f:
        data = json.load(f)
data[name] = pub
with open(p, "w", encoding="utf-8") as f:
    json.dump(data, f)
os.chmod(p, 0o600)
PYJ

  # Aplicar sem derrubar peers conectados
  wg syncconf "$WG_IF" <(wg-quick strip "$WG_IF")

  echo ""
  echo -e "${C_GREEN}[OK]${C_RESET} Cliente '${cname}' criado e ativado sem derrubar outros tuneis!"
  echo "Arquivo seguro gerado em: ${out_file} (permissao 600)"
  echo -e "${C_DIM}Use a opcao 5 do menu para gerar QR code ou instrucoes de transferencia.${C_RESET}"
  pause_enter
}

list_clients() {
  echo ""
  echo -e "${C_CYAN}${C_BOLD}=== CLIENTES CADASTRADOS E STATUS AO VIVO (CHAVES REDIGIDAS) ===${C_RESET}"
  echo -e "${C_DIM}Legenda: [LAN] = Split-Tunnel (.2-.126) | [GATEWAY] = Full-Tunnel isolado (.129-.254)${C_RESET}"
  echo ""
  python3 - "$WG_CONF" "$CLIENTS_JSON" "$WG_IF" <<'PY'
import ipaddress, json, os, subprocess, sys

wg_conf, clients_json, iface = sys.argv[1], sys.argv[2], sys.argv[3]
pub_to_name = {}
if os.path.exists(clients_json):
    try:
        with open(clients_json, "r", encoding="utf-8") as f:
            for name, pub in json.load(f).items():
                pub_to_name[pub.strip()] = name
    except Exception:
        pass

# Ler peers do wg0.conf (sem imprimir nenhuma chave)
server_net = None
peers_conf = []
sec = ""
cur = {}
if os.path.exists(wg_conf):
    with open(wg_conf, "r", encoding="utf-8") as f:
        for raw in f:
            line = raw.strip()
            if not line:
                continue
            if line.startswith("#") and sec == "peer" and "comment" not in cur:
                cur["comment"] = line[1:].strip()
                continue
            if line.startswith("#"):
                continue
            if line.startswith("[") and line.endswith("]"):
                if sec == "peer" and cur:
                    peers_conf.append(cur)
                sec = line[1:-1].strip().lower()
                cur = {}
            elif "=" in line:
                k, v = [x.strip() for x in line.split("=", 1)]
                kl = k.lower()
                if sec == "interface" and kl == "address":
                    server_net = ipaddress.ip_interface(v.split(",")[0].strip()).network
                elif sec == "peer":
                    if kl == "publickey":
                        cur["pub"] = v
                    elif kl == "allowedips":
                        cur["allowed"] = v
    if sec == "peer" and cur:
        peers_conf.append(cur)

# Ler status ao vivo via `wg show <iface> dump` (nao imprimir chaves!)
live = {}
try:
    out = subprocess.check_output(["wg", "show", iface, "dump"], text=True, stderr=subprocess.DEVNULL)
    for idx, ln in enumerate(out.splitlines()):
        if idx == 0:
            continue
        cols = ln.split("\t")
        if len(cols) >= 7:
            live[cols[0]] = {
                "hs": int(cols[4]) if cols[4].isdigit() else 0,
                "rx": int(cols[5]) if cols[5].isdigit() else 0,
                "tx": int(cols[6]) if cols[6].isdigit() else 0,
            }
except Exception:
    pass

lan_sub = gw_sub = None
if server_net and server_net.prefixlen == 24:
    subs = list(server_net.subnets(new_prefix=25))
    lan_sub, gw_sub = subs[0], subs[1]

import time
now = int(time.time())
print(f"{'NOME':<20} {'MODELO':<10} {'IP VPN':<18} {'HANDSHAKE':<16} {'RX/TX (bytes)'}")
print("-" * 82)
if not peers_conf:
    print("(nenhum peer cadastrado)")
for p in peers_conf:
    pub = p.get("pub", "")
    name = pub_to_name.get(pub, p.get("comment", "sem-nome").split()[0][:18])
    allowed = p.get("allowed", "-")
    model = "?"
    try:
        ip_obj = ipaddress.ip_network(allowed.split(",")[0].strip(), strict=False).network_address
        if lan_sub and ip_obj in lan_sub:
            model = "[LAN]"
        elif gw_sub and ip_obj in gw_sub:
            model = "[GATEWAY]"
    except Exception:
        pass
    st = live.get(pub, {})
    hs = st.get("hs", 0)
    if hs == 0:
        hs_txt = "nunca"
    else:
        diff = max(0, now - hs)
        hs_txt = f"ha {diff}s" if diff < 120 else f"ha {diff // 60}m"
    rx_tx = f"{st.get('rx', 0)} / {st.get('tx', 0)}"
    print(f"{name:<20} {model:<10} {allowed:<18} {hs_txt:<16} {rx_tx}")
PY
  pause_enter
}

remove_client() {
  echo ""
  echo -e "${C_RED}${C_BOLD}=== REMOVER / REVOGAR CLIENTE ===${C_RESET}"
  echo -e "${C_DIM}Legenda: Faz backup automatico, remove o peer de wg0.conf/clients.json"
  echo -e "         e sincroniza com 'wg syncconf' sem derrubar os demais clientes.${C_RESET}"
  echo ""
  local cname
  read -r -p "Digite o nome EXATO do cliente para revogar: " cname
  if [[ -z "$cname" ]]; then
    echo "Cancelado."; pause_enter; return
  fi
  local confirm
  read -r -p "Tem certeza que deseja REVOGAR '${cname}'? [s/N]: " confirm
  if [[ "${confirm,,}" != "s" ]]; then
    echo "Cancelado."; pause_enter; return
  fi

  do_backup >/dev/null
  python3 - "$WG_CONF" "$CLIENTS_JSON" "$cname" <<'PYR'
import json, os, sys
wg_conf, clients_json, target = sys.argv[1], sys.argv[2], sys.argv[3]
if not os.path.exists(clients_json):
    print("ERRO: clients.json nao encontrado.", file=sys.stderr)
    sys.exit(1)
with open(clients_json, "r", encoding="utf-8") as f:
    data = json.load(f)
if target not in data:
    print(f"ERRO: cliente '{target}' nao encontrado em clients.json.", file=sys.stderr)
    sys.exit(1)
target_pub = data.pop(target).strip()

with open(wg_conf, "r", encoding="utf-8") as f:
    content = f.read()

blocks = []
cur = []
for line in content.splitlines(keepends=True):
    if line.strip().startswith("[") and line.strip().endswith("]"):
        if cur:
            blocks.append("".join(cur))
        cur = [line]
    else:
        cur.append(line)
if cur:
    blocks.append("".join(cur))

kept = []
removed = False
for blk in blocks:
    first = blk.strip().splitlines()[0].strip().lower() if blk.strip() else ""
    if first == "[peer]":
        is_match = False
        for ln in blk.splitlines():
            s = ln.strip()
            if "=" in s and s.split("=", 1)[0].strip().lower() == "publickey":
                if s.split("=", 1)[1].strip() == target_pub:
                    is_match = True
        if is_match:
            removed = True
            continue
    kept.append(blk)

if not removed:
    print("AVISO: peer nao estava presente em wg0.conf; apenas clients.json sera atualizado.")

with open(wg_conf, "w", encoding="utf-8") as f:
    f.write("".join(kept).rstrip() + "\n")
os.chmod(wg_conf, 0o600)

with open(clients_json, "w", encoding="utf-8") as f:
    json.dump(data, f)
os.chmod(clients_json, 0o600)
print(f"REMOVIDO_OK:{target}")
PYR
  if [[ -f "${CLIENTS_DIR}/${cname}.conf" ]]; then
    local del_f
    read -r -p "Apagar tambem o arquivo '${CLIENTS_DIR}/${cname}.conf'? [s/N]: " del_f
    [[ "${del_f,,}" == "s" ]] && rm -f "${CLIENTS_DIR}/${cname}.conf"
  fi
  wg syncconf "$WG_IF" <(wg-quick strip "$WG_IF")
  echo -e "${C_GREEN}[OK]${C_RESET} Cliente revogado e interface sincronizada."
  pause_enter
}

export_client() {
  echo ""
  echo -e "${C_BLUE}${C_BOLD}=== EXPORTAR PERFIL / QR CODE ===${C_RESET}"
  echo -e "${C_DIM}Legenda: Gera link temporario HTTPS do TurnKey (addprofile), QR ASCII no terminal"
  echo -e "         (se 'qrencode' estiver instalado) ou mostra o comando scp seguro.${C_RESET}"
  echo ""
  ls -1 "${CLIENTS_DIR}"/*.conf 2>/dev/null | xargs -r -n1 basename | sed 's/\.conf$//' || echo "(nenhum arquivo .conf)"
  echo ""
  local cname
  read -r -p "Nome do cliente a exportar: " cname
  local cfile="${CLIENTS_DIR}/${cname}.conf"
  if [[ ! -f "$cfile" ]]; then
    echo -e "${C_RED}[ERRO]${C_RESET} Arquivo nao encontrado: ${cfile}"
    pause_enter; return
  fi
  echo ""
  echo "  [a] Link temporario HTTPS / QR Code (TurnKey /var/www/wireguard/bin/addprofile)"
  echo "  [b] Mostrar QR Code ASCII no terminal (requer qrencode)"
  echo "  [c] Mostrar comando scp seguro para baixar no computador administrador"
  read -r -p "Escolha [a/b/c]: " emode
  case "${emode,,}" in
    a)
      if [[ -x /var/www/wireguard/bin/addprofile ]]; then
        /var/www/wireguard/bin/addprofile "$cname"
        echo -e "${C_DIM}Dica: dentro da LAN, troque o IP publico da URL pelo IP LAN do servidor.${C_RESET}"
      else
        echo -e "${C_YELLOW}[AVISO]${C_RESET} Utilitario addprofile nao encontrado neste servidor."
      fi
      ;;
    b)
      if command -v qrencode >/dev/null 2>&1; then
        echo -e "${C_YELLOW}[ATENCAO]${C_RESET} O QR code abaixo contem a chave privada. Nao compartilhe capturas de tela!"
        qrencode -t ansiutf8 < "$cfile"
      else
        echo -e "${C_YELLOW}[AVISO]${C_RESET} 'qrencode' nao instalado. Use opcao [a] ou [c]."
      fi
      ;;
    c)
      local srv_ip
      srv_ip="$(ip -4 -br addr show scope global 2>/dev/null | awk 'NR==1{print $3}' | cut -d/ -f1)"
      echo "Execute no seu computador administrador:"
      echo "  scp -o PubkeyAuthentication=no -o PreferredAuthentications=password,keyboard-interactive -o IdentityAgent=none root@${srv_ip:-<SERVER_LAN_IP>}:${cfile} ~/Downloads/"
      echo -e "${C_DIM}Apague a copia de ~/Downloads/ apos importar no aplicativo WireGuard.${C_RESET}"
      ;;
    *) echo "Opcao invalida." ;;
  esac
  pause_enter
}

run_health() {
  echo ""
  echo -e "${C_CYAN}${C_BOLD}=== SAUDE DA VPN (HEALTH-CHECK) ===${C_RESET}"
  if [[ -f "${SCRIPT_DIR}/health-check.sh" ]]; then
    bash "${SCRIPT_DIR}/health-check.sh" "$WG_IF" || true
  else
    echo "Servico: $(systemctl is-active "wg-quick@${WG_IF}" 2>/dev/null || echo inativo) / boot: $(systemctl is-enabled "wg-quick@${WG_IF}" 2>/dev/null || echo desconhecido)"
    ip -4 addr show dev "$WG_IF" 2>/dev/null || true
    ip route show dev "$WG_IF" 2>/dev/null || true
    echo "net.ipv4.ip_forward = $(sysctl -n net.ipv4.ip_forward 2>/dev/null || echo ?)"
    (wg show "$WG_IF" 2>&1 || true) | redact_wg
  fi
  pause_enter
}

show_firewall() {
  echo ""
  echo -e "${C_CYAN}${C_BOLD}=== REGRAS E CONTADORES DO FIREWALL ===${C_RESET}"
  echo -e "${C_DIM}Legenda: Os contadores 'pkts/bytes' comprovam pacotes permitidos ou bloqueados.${C_RESET}"
  if command -v nft >/dev/null 2>&1 && nft list table inet wg_policy >/dev/null 2>&1; then
    nft list table inet wg_policy
  elif command -v iptables >/dev/null 2>&1 && iptables -L WG_INPUT >/dev/null 2>&1; then
    echo "--- WG_INPUT ---"; iptables -L WG_INPUT -n -v
    echo "--- WG_FORWARD ---"; iptables -L WG_FORWARD -n -v
    echo "--- WG_NAT ---"; iptables -t nat -L WG_NAT -n -v
    echo "--- WG6_INPUT ---"; ip6tables -L WG6_INPUT -n -v 2>/dev/null || true
    echo "--- WG6_FORWARD ---"; ip6tables -L WG6_FORWARD -n -v 2>/dev/null || true
  else
    echo -e "${C_YELLOW}[AVISO]${C_RESET} Nenhuma chain WireGuard (wg_policy / WG_*) encontrada."
  fi
  pause_enter
}

reload_or_restart() {
  echo ""
  echo -e "${C_CYAN}${C_BOLD}=== RECARREGAR OU REINICIAR WIREGUARD ===${C_RESET}"
  echo "  [a] syncconf (recarrega peers sem derrubar conexoes ativas)"
  echo "  [b] restart completo (recarrega interface, MTU e firewall — ~1s de queda)"
  read -r -p "Escolha [a/b]: " rmode
  case "${rmode,,}" in
    a)
      wg syncconf "$WG_IF" <(wg-quick strip "$WG_IF")
      echo -e "${C_GREEN}[OK]${C_RESET} Peers sincronizados."
      ;;
    b)
      systemctl restart "wg-quick@${WG_IF}"
      echo -e "${C_GREEN}[OK]${C_RESET} Servico reiniciado: $(systemctl is-active "wg-quick@${WG_IF}")"
      ;;
    *) echo "Opcao invalida." ;;
  esac
  pause_enter
}

adjust_mtu() {
  echo ""
  echo -e "${C_YELLOW}${C_BOLD}=== AJUSTAR MTU DOS PERFIS ===${C_RESET}"
  echo -e "${C_DIM}Legenda: 1420 = padrao Ethernet (1500) | 1412 = PPPoE (1492) | 1380 = folga movel.${C_RESET}"
  local new_mtu
  read -r -p "Novo valor de MTU [1412]: " new_mtu
  new_mtu="${new_mtu:-1412}"
  if [[ ! "$new_mtu" =~ ^[0-9]+$ ]] || (( new_mtu < 1280 || new_mtu > 1500 )); then
    echo -e "${C_RED}[ERRO]${C_RESET} MTU invalido (1280..1500)."; pause_enter; return
  fi
  local confirm
  read -r -p "Aplicar MTU = ${new_mtu} em ${WG_CONF} e clientes + reiniciar ${WG_IF}? [s/N]: " confirm
  if [[ "${confirm,,}" != "s" ]]; then
    echo "Cancelado."; pause_enter; return
  fi
  do_backup >/dev/null
  for f in "$WG_CONF" "${CLIENTS_DIR}"/*.conf; do
    [[ -f "$f" ]] || continue
    if grep -qE '^[[:space:]]*MTU[[:space:]]*=' "$f"; then
      sed -i -E "s/^([[:space:]]*MTU[[:space:]]*=).*/\1 ${new_mtu}/" "$f"
    else
      sed -i "/^\[Interface\]/a MTU = ${new_mtu}" "$f"
    fi
    chmod 600 "$f"
  done
  systemctl restart "wg-quick@${WG_IF}"
  echo -e "${C_GREEN}[OK]${C_RESET} MTU atualizado para ${new_mtu} e ${WG_IF} reiniciada."
  echo -e "${C_DIM}Lembre-se de reimportar os perfis atualizados nos dispositivos clientes.${C_RESET}"
  pause_enter
}

quick_diag() {
  echo ""
  echo -e "${C_CYAN}${C_BOLD}=== DIAGNOSTICO RAPIDO ===${C_RESET}"
  echo "--- Rotas ---"; ip route show
  echo "--- Sysctl ---"; sysctl net.ipv4.ip_forward net.ipv6.conf.all.forwarding
  echo "--- Portas em escuta ---"; ss -tulpn
  echo "--- Logs recentes wg-quick@${WG_IF} ---"
  journalctl -u "wg-quick@${WG_IF}" -n 15 --no-pager 2>/dev/null || true
  pause_enter
}

run_audit() {
  echo ""
  echo -e "${C_CYAN}${C_BOLD}=== AUDITORIA SOMENTE LEITURA (CHAVES REDIGIDAS) ===${C_RESET}"
  if [[ -f "${SCRIPT_DIR}/audit.sh" ]]; then
    bash "${SCRIPT_DIR}/audit.sh"
  else
    (wg show 2>&1 || true) | redact_wg
    ip -br addr
    ip route show
  fi
  pause_enter
}

show_banner() {
  local info server_addr server_port mtu lan_pool gw_pool ep _lif lnet
  info="$(get_server_info)"
  IFS='|' read -r server_addr server_port mtu lan_pool gw_pool ep _lif lnet <<< "$info"
  local svc_state
  svc_state="$(systemctl is-active "wg-quick@${WG_IF}" 2>/dev/null || echo "desconhecido")"

  [[ -t 1 ]] && clear || true
  echo -e "${C_CYAN}${C_BOLD}"
  echo "╔══════════════════════════════════════════════════════════════════════════════╗"
  echo "║          WIREGUARD VPN · TURNKEY LINUX — PAINEL DE CONTROLE DE CLIENTES      ║"
  echo "╚══════════════════════════════════════════════════════════════════════════════╝"
  echo -e "${C_RESET}"
  echo -e "  ${C_BOLD}Interface:${C_RESET} ${WG_IF} (${server_addr})   ${C_BOLD}Porta:${C_RESET} UDP ${server_port}   ${C_BOLD}MTU:${C_RESET} ${mtu}   ${C_BOLD}Status:${C_RESET} ${svc_state}"
  echo -e "  ${C_BOLD}LAN:${C_RESET} ${lnet:-nao-detectada}   ${C_BOLD}Pool LAN:${C_RESET} ${lan_pool}   ${C_BOLD}Pool Gateway:${C_RESET} ${gw_pool}"
  echo -e "  ${C_DIM}Nota de seguranca: nenhuma chave privada/publica e exibida por este menu.${C_RESET}"
  echo ""
  echo -e "  ${C_GREEN}${C_BOLD}[ GESTAO DE CLIENTES ]${C_RESET}"
  echo -e "   ${C_BOLD}1)${C_RESET} Criar cliente Modelo 1 — ${C_GREEN}CLIENT_LAN${C_RESET}     ${C_DIM}(Split-Tunnel: LAN + servidor + peers LAN)${C_RESET}"
  echo -e "   ${C_BOLD}2)${C_RESET} Criar cliente Modelo 2 — ${C_YELLOW}CLIENT_GATEWAY${C_RESET} ${C_DIM}(Full-Tunnel isolado: so Internet via NAT)${C_RESET}"
  echo -e "   ${C_BOLD}3)${C_RESET} Listar clientes e status ao vivo         ${C_DIM}(modelo, IP VPN, handshake e RX/TX)${C_RESET}"
  echo -e "   ${C_BOLD}4)${C_RESET} Remover / revogar cliente                ${C_DIM}(backup automatico + syncconf sem queda)${C_RESET}"
  echo -e "   ${C_BOLD}5)${C_RESET} Exportar perfil / QR Code                ${C_DIM}(addprofile HTTPS, qrencode ou scp)${C_RESET}"
  echo ""
  echo -e "  ${C_BLUE}${C_BOLD}[ OPERACAO, FIREWALL E MANUTENCAO ]${C_RESET}"
  echo -e "   ${C_BOLD}6)${C_RESET} Verificar saude da VPN (health-check)    ${C_DIM}(servico, /24, rota, sysctl, permissoes)${C_RESET}"
  echo -e "   ${C_BOLD}7)${C_RESET} Ver regras e contadores do Firewall      ${C_DIM}(audita bloqueios de isolamento ao vivo)${C_RESET}"
  echo -e "   ${C_BOLD}8)${C_RESET} Recarregar / Reiniciar WireGuard         ${C_DIM}(syncconf sem queda ou restart completo)${C_RESET}"
  echo -e "   ${C_BOLD}9)${C_RESET} Fazer backup protegido                   ${C_DIM}(/root/backup-wg + SHA256SUMS, chmod 700)${C_RESET}"
  echo -e "  ${C_BOLD}10)${C_RESET} Ajustar MTU dos perfis                  ${C_DIM}(1420 padrao | 1412 PPPoE | 1380 movel)${C_RESET}"
  echo -e "  ${C_BOLD}11)${C_RESET} Diagnostico rapido                      ${C_DIM}(rotas, sysctl, portas e logs recentes)${C_RESET}"
  echo -e "  ${C_BOLD}12)${C_RESET} Auditoria completa somente leitura      ${C_DIM}(audit.sh com chaves redigidas)${C_RESET}"
  echo ""
  echo -e "   ${C_BOLD}0)${C_RESET} Sair"
  echo "──────────────────────────────────────────────────────────────────────────────"
}

main() {
  require_root
  while true; do
    show_banner
    read -r -p "Escolha uma opcao [0-12]: " opt || exit 0
    case "$opt" in
      1)  create_client "lan" ;;
      2)  create_client "gw" ;;
      3)  list_clients ;;
      4)  remove_client ;;
      5)  export_client ;;
      6)  run_health ;;
      7)  show_firewall ;;
      8)  reload_or_restart ;;
      9)  do_backup; pause_enter ;;
      10) adjust_mtu ;;
      11) quick_diag ;;
      12) run_audit ;;
      0)  echo "Encerrando painel WireGuard."; exit 0 ;;
      *)  echo -e "${C_RED}[ERRO]${C_RESET} Opcao invalida. Digite um numero de 0 a 12."; sleep 1 ;;
    esac
  done
}

main
