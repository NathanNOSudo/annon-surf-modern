#!/usr/bin/env bash

# Ensure the script is run as root
if [ "$EUID" -ne 0 ]; then
    echo "[-] Please run as root (sudo)."
    exit 1
fi

# Configuration Variables
TOR_UID=$(id -u debian-tor 2>/dev/null)
TOR_PORT="9040"
TOR_DNSPORT="5353"
NON_TOR_NETS=("127.0.0.0/8" "10.0.0.0/8" "172.16.0.0/12" "192.168.0.0/16")

# Check if debian-tor user exists
if [ -z "$TOR_UID" ]; then
    echo "[-] 'debian-tor' user not found. Is Tor installed?"
    exit 1
fi

# Function to check and install missing dependencies
check_dependencies() {
    echo "[*] Checking essential dependencies..."
    local dependencies=("tor" "iptables" "curl")
    local missing=()

    for pkg in "${dependencies[@]}"; do
        if ! command -v "$pkg" &> /dev/null; then
            missing+=("$pkg")
        fi
    done

    if [ ${#missing[@]} -ne 0 ]; then
        echo "[*] Installing missing dependencies: ${missing[*]}"
        apt-get update -y && apt-get install -y "${missing[@]}"
    else
        echo "[+] All core dependencies are present."
    fi
}

# Configure Tor daemon for transparent proxying
configure_tor() {
    echo "[*] Configuring Tor for transparent proxying..."
    
    # Backup original torrc if not already backed up
    if [ ! -f /etc/tor/torrc.bak ]; then
        cp /etc/tor/torrc /etc/tor/torrc.bak
    fi

    # Ensure TransPort and DNSPort configurations exist
    if ! grep -q "TransPort $TOR_PORT" /etc/tor/torrc; then
        echo "TransPort $TOR_PORT" >> /etc/tor/torrc
    fi
    if ! grep -q "DNSPort $TOR_DNSPORT" /etc/tor/torrc; then
        echo "DNSPort $TOR_DNSPORT" >> /etc/tor/torrc
    fi

    systemctl restart tor
}

start_anon() {
    check_dependencies
    configure_tor

    echo "[*] Initializing routing tables and tracking..."
    
    # Flush existing iptables rules
    iptables -F
    iptables -t nat -F

    echo "[*] Setting up Tor routing rules..."

    # Allow local traffic and bypass Tor for private IP ranges (LAN)
    for net in "${NON_TOR_NETS[@]}"; do
        iptables -t nat -A OUTPUT -d "$net" -j RETURN
    done

    # Route DNS traffic to Tor's DNSPort
    iptables -t nat -A OUTPUT -p udp --dport 53 -j REDIRECT --to-ports "$TOR_DNSPORT"
    iptables -t nat -A OUTPUT -p tcp --dport 53 -j REDIRECT --to-ports "$TOR_DNSPORT"

    # Route all other TCP traffic through Tor's TransPort
    iptables -t nat -A OUTPUT -p tcp -m owner ! --uid-owner "$TOR_UID" -j REDIRECT --to-ports "$TOR_PORT"

    # Block all remaining non-Tor traffic (Kill-switch mechanism)
    iptables -A OUTPUT -m owner ! --uid-owner "$TOR_UID" -j DROP

    # Explicitly configure malicious DNS leak safeguards
    if [ -f /etc/resolv.conf ]; then
        cp /etc/resolv.conf /etc/resolv.conf.bak
        echo "nameserver 127.0.0.1" > /etc/resolv.conf
    fi

    echo "[+] AnonSurf Active. Verifying public IP status..."
    sleep 3
    local current_ip
    current_ip=$(curl -s --max-time 10 https://check.torproject.org/api/ip || echo "Error verifying IP")
    echo "[+] Current External Routing IP: $current_ip"
}

stop_anon() {
    echo "[*] Tearing down rules and restoring normal operations..."

    # Flush routing rules
    iptables -F
    iptables -t nat -F

    # Restore DNS settings if a backup exists
    if [ -f /etc/resolv.conf.bak ]; then
        mv /etc/resolv.conf.bak /etc/resolv.conf
    fi

    # Restore default Tor configuration if wanted
    if [ -f /etc/tor/torrc.bak ]; then
        mv /etc/tor/torrc.bak /etc/tor/torrc
        systemctl restart tor
    fi

    echo "[+] System returned to clear-net status."
}

status_anon() {
    echo "[*] Checking current network configurations..."
    iptables -t nat -L -n -v
}

case "$1" in
    start)
        start_anon
        ;;
    stop)
        stop_anon
        ;;
    status)
        status_anon
        ;;
    *)
        echo "Usage: $0 {start|stop|status}"
        exit 1
        ;;
esac
