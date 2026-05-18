# annon-surf-modern
A modernized, lightweight bash script for Kali Linux that forces system-wide TCP and DNS traffic through the Tor network with a fail-safe kill-switch. Zero dependency bloat, fixed for current rolling packages.

# Modern AnonSurf for Kali Linux

A modernized, lightweight bash utility designed to force all system-wide TCP and DNS traffic through the Tor network natively on Kali Linux. 

Unlike older community forks that suffer from heavy dependency issues, broken repository links, or deprecated syntax, this script uses raw `iptables` manipulations combined with explicit Tor transparent proxy declarations to ensure a clean, stable run every time.

## How It Works Under the Hood

When you initiate the script, it changes how your system interfaces with the network layer by executing three core phases:

### 1. Transparent Proxy Configuration (`torrc`)
The script verifies that your local Tor daemon is listening natively for transparent traffic. It appends the following options to your Tor configuration profile (`/etc/tor/torrc`):
* `TransPort 9040`: Directs Tor to listen for raw network packets routed to it via packet filtering.
* `DNSPort 5353`: Tells Tor to act as a local domain resolution provider to catch outbound lookups.

### 2. Firewall Layer Manipulation (`iptables`)
The script flushes existing packet filtering matrices and constructs a locked down routing model:
* **LAN Bypass:** Private networking subnets (`10.0.0.0/8`, `192.168.0.0/16`, etc.) are explicitly ignored so you do not lose SSH access or local network connectivity.
* **DNS Redirection:** Outbound traffic hitting port 53 (UDP/TCP) is intercepted and bounced to port 5353.
* **Global Proxying:** Every TCP packet originating from an application *not* owned by the `debian-tor` system user is forced onto port 9040.
* **Kill-Switch:** Any raw packet trying to sneak out over clear-net that isn't originating from the Tor daemon itself is dropped via a fallback rule (`DROP`).

### 3. DNS Leak Prevention
Modifying iptables isn't enough if your applications attempt to resolve domain names via unsafe servers. The script backs up your local resolver profile and explicitly points `/etc/resolv.conf` to loopback (`127.0.0.1`), forcing total reliance on Tor's internal resolver.

---

## Installation & Usage

### Prerequisites
You must execute this tool on a Debian-based architecture (optimized specifically for current Kali Linux distributions) with administrative (`root`) privileges.

```bash
# Clone the repository
git clone [https://github.com/YOUR_USERNAME/kali-anonsurf-modern.git](https://github.com/YOUR_USERNAME/kali-anonsurf-modern.git)
cd kali-anonsurf-modern

# Mark the script as executable
chmod +x anonsurf.sh
