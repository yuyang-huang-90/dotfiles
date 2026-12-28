#! /bin/bash
set -e

if [ $# -ne 3 ]; then
    echo "Usage: $0 AP_IF WAN_IF AP_IP   (AP_IP is the AP's address in a /24)" >&2
    exit 1
fi
AP_IF=$1
WAN_IF=$2
AP_IP=$3

set -x

ensure_rule() {
    local table=$1
    shift
    if sudo iptables -t "$table" -C "$@"; then
        return 0
    else
        local status=$?
        if [ "$status" -ne 1 ]; then
            return "$status"
        fi
    fi
    sudo iptables -t "$table" -A "$@"
}

sudo ifconfig "$AP_IF" "$AP_IP" netmask 255.255.255.0

sudo systemctl restart hostapd
sudo systemctl restart dnsmasq

ensure_rule filter FORWARD -i "$AP_IF" -o "$WAN_IF" -s "$AP_IP/24" -j ACCEPT
ensure_rule filter FORWARD -i "$WAN_IF" -o "$AP_IF" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
ensure_rule nat POSTROUTING -s "$AP_IP/24" -o "$WAN_IF" -j MASQUERADE
