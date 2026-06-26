#!/usr/bin/env bash
###############################################################################
#  GhostVPN33  -  WireGuard VPN auto-opsaetning til en frisk Ubuntu-server
#  (lavet til Oracle Cloud Always Free, men virker paa enhver Ubuntu/Debian).
#
#  Hvad den goer:
#   - Installerer WireGuard
#   - Laver server-noegler + konfiguration
#   - Slaar IP-forwarding + NAT til (saa al din trafik gaar gennem serveren)
#   - Aabner firewall for VPN-porten
#   - Laver FAERDIGE profiler til din PC og din telefon (telefon faar QR-kode)
#
#  KOR SOM ROOT paa serveren:   sudo bash setup-wireguard.sh
###############################################################################
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then echo "Kor som root:  sudo bash $0"; exit 1; fi

WG_DIR=/etc/wireguard
PORT=51820
NET=10.66.66          # privat VPN-netvaerk
SERVER_IP=${NET}.1
CLIENTS_DIR=$WG_DIR/clients
DNS=1.1.1.1

echo "==> Finder netvaerkskort og offentlig IP ..."
NIC=$(ip route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')
PUBIP=$(curl -s --max-time 8 https://api.ipify.org || true)
[ -z "${PUBIP:-}" ] && PUBIP=$(curl -s --max-time 8 https://ifconfig.me || true)
echo "    Kort: $NIC   Offentlig IP: ${PUBIP:-<ukendt - udfyld manuelt>}"

echo "==> Installerer WireGuard ..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y -qq
apt-get install -y -qq wireguard qrencode iptables curl

echo "==> Slaar IP-forwarding til ..."
echo "net.ipv4.ip_forward=1" >/etc/sysctl.d/99-ghostvpn33.conf
sysctl -q --system

umask 077
mkdir -p "$CLIENTS_DIR"

echo "==> Laver server-noegler ..."
if [ ! -f "$WG_DIR/server_private.key" ]; then
  wg genkey | tee "$WG_DIR/server_private.key" | wg pubkey >"$WG_DIR/server_public.key"
fi
SERVER_PRIV=$(cat "$WG_DIR/server_private.key")
SERVER_PUB=$(cat "$WG_DIR/server_public.key")

# ---- helper: lav en klient og returner dens [Peer]-blok til serveren ----
make_client () {
  local name=$1 ip=$2
  local priv pub psk
  priv=$(wg genkey)
  pub=$(echo "$priv" | wg pubkey)
  psk=$(wg genpsk)

  cat >"$CLIENTS_DIR/$name.conf" <<EOF
[Interface]
PrivateKey = $priv
Address = ${NET}.${ip}/32
DNS = $DNS

[Peer]
PublicKey = $SERVER_PUB
PresharedKey = $psk
Endpoint = ${PUBIP}:${PORT}
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
EOF

  # gem peer-blok til server-config
  cat >>"$WG_DIR/_peers.tmp" <<EOF

[Peer]
# $name
PublicKey = $pub
PresharedKey = $psk
AllowedIPs = ${NET}.${ip}/32
EOF
}

rm -f "$WG_DIR/_peers.tmp"
echo "==> Laver profiler til PC og telefon ..."
make_client "pc"    2
make_client "phone" 3

echo "==> Skriver server-konfiguration ..."
cat >"$WG_DIR/wg0.conf" <<EOF
[Interface]
Address = ${SERVER_IP}/24
ListenPort = ${PORT}
PrivateKey = ${SERVER_PRIV}
# aabn firewall + NAT mens VPN'en koerer.
# VIGTIGT: -I FORWARD 1 (indsaet OEVERST) - Oracle's Ubuntu har en REJECT-regel oeverst i
# FORWARD-kaeden. Bruger man -A (append) lander ACCEPT under REJECT, og al trafik afvises.
PostUp = iptables -I INPUT -p udp --dport ${PORT} -j ACCEPT; iptables -I FORWARD 1 -i wg0 -j ACCEPT; iptables -I FORWARD 1 -o wg0 -j ACCEPT; iptables -t nat -A POSTROUTING -o ${NIC} -j MASQUERADE
PostDown = iptables -D INPUT -p udp --dport ${PORT} -j ACCEPT; iptables -D FORWARD -i wg0 -j ACCEPT; iptables -D FORWARD -o wg0 -j ACCEPT; iptables -t nat -D POSTROUTING -o ${NIC} -j MASQUERADE
EOF
cat "$WG_DIR/_peers.tmp" >>"$WG_DIR/wg0.conf"
rm -f "$WG_DIR/_peers.tmp"
chmod 600 "$WG_DIR/wg0.conf"

echo "==> Starter VPN'en (og ved genstart) ..."
systemctl enable wg-quick@wg0 >/dev/null 2>&1 || true
systemctl restart wg-quick@wg0

echo ""
echo "###############################################################"
echo "  GhostVPN33 KOERER!  Offentlig IP: ${PUBIP}  Port: ${PORT}/udp"
echo "###############################################################"
echo ""
echo ">>> TELEFON: scan denne QR-kode i WireGuard-appen (Tilfoej tunnel -> scan):"
echo ""
qrencode -t ansiutf8 <"$CLIENTS_DIR/phone.conf"
echo ""
echo ">>> PC: kopier teksten herunder ind i en fil 'GhostVPN33-pc.conf'"
echo "        og importer den i WireGuard-appen til Windows:"
echo "------------------------------------------------------------------"
cat "$CLIENTS_DIR/pc.conf"
echo "------------------------------------------------------------------"
echo ""
echo "Profiler er ogsaa gemt paa serveren i:  $CLIENTS_DIR/"
echo "HUSK: i Oracle-konsollen skal UDP-port ${PORT} vaere aaben (se README)."
