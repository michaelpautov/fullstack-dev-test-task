#!/usr/bin/env bash
#
# deploy-ghost.sh — One-click Ghost blog deployment on Hetzner VPS
#
# Features:
#   - Creates a Hetzner Cloud VPS with Ghost blog (Docker)
#   - No public SSH access — only through Tailscale tunnel
#   - Firewall allows only HTTP/HTTPS traffic
#
# Prerequisites:
#   - Hetzner Cloud API token (https://console.hetzner.cloud → API Tokens)
#   - Tailscale auth key (https://login.tailscale.com/admin/settings/keys)
#   - curl and jq installed locally
#
# Usage:
#   export HETZNER_API_TOKEN="your-hetzner-token"
#   export TAILSCALE_AUTH_KEY="tskey-auth-xxxxx"
#   ./deploy-ghost.sh [--domain example.com] [--location fsn1] [--server-type cx22]
#

set -euo pipefail

# ─────────────────────────────────────────────
# Configuration defaults
# ─────────────────────────────────────────────
DOMAIN="${DOMAIN:-blog.example.com}"
SERVER_NAME="${SERVER_NAME:-ghost-blog}"
SERVER_TYPE="${SERVER_TYPE:-cx22}"        # 2 vCPU, 4GB RAM, ~€4/mo
IMAGE="${IMAGE:-ubuntu-24.04}"
LOCATION="${LOCATION:-fsn1}"             # Falkenstein, Germany
HETZNER_API="https://api.hetzner.cloud/v1"
FIREWALL_NAME="${SERVER_NAME}-fw"

# ─────────────────────────────────────────────
# Parse arguments
# ─────────────────────────────────────────────
while [[ $# -gt 0 ]]; do
    case $1 in
        --domain)    DOMAIN="$2"; shift 2 ;;
        --location)  LOCATION="$2"; shift 2 ;;
        --server-type) SERVER_TYPE="$2"; shift 2 ;;
        --name)      SERVER_NAME="$2"; FIREWALL_NAME="${SERVER_NAME}-fw"; shift 2 ;;
        --help)
            echo "Usage: $0 [--domain example.com] [--location fsn1] [--server-type cx22] [--name ghost-blog]"
            echo ""
            echo "Required environment variables:"
            echo "  HETZNER_API_TOKEN   Hetzner Cloud API token"
            echo "  TAILSCALE_AUTH_KEY  Tailscale auth key (generate at https://login.tailscale.com/admin/settings/keys)"
            echo ""
            echo "Options:"
            echo "  --domain       Blog domain (default: blog.example.com)"
            echo "  --location     Hetzner datacenter: fsn1, nbg1, hel1, ash, hil (default: fsn1)"
            echo "  --server-type  Server type: cx22, cx32, cx42 (default: cx22)"
            echo "  --name         Server name (default: ghost-blog)"
            exit 0
            ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

# ─────────────────────────────────────────────
# Validate required environment variables
# ─────────────────────────────────────────────
if [[ -z "${HETZNER_API_TOKEN:-}" ]]; then
    echo "ERROR: HETZNER_API_TOKEN is not set."
    echo "  Get one at: https://console.hetzner.cloud → Select project → Security → API Tokens"
    exit 1
fi

if [[ -z "${TAILSCALE_AUTH_KEY:-}" ]]; then
    echo "ERROR: TAILSCALE_AUTH_KEY is not set."
    echo "  Generate one at: https://login.tailscale.com/admin/settings/keys"
    echo "  Recommended: reusable, pre-approved, with tag 'tag:server'"
    exit 1
fi

# Check local dependencies
for cmd in curl jq base64; do
    if ! command -v "$cmd" &> /dev/null; then
        echo "ERROR: '$cmd' is required but not installed."
        exit 1
    fi
done

echo "╔══════════════════════════════════════════════╗"
echo "║  Ghost Blog — One-Click Deploy to Hetzner   ║"
echo "╚══════════════════════════════════════════════╝"
echo ""
echo "  Server:    ${SERVER_NAME} (${SERVER_TYPE})"
echo "  Location:  ${LOCATION}"
echo "  Domain:    ${DOMAIN}"
echo "  Image:     ${IMAGE}"
echo "  Tunnel:    Tailscale (no public SSH)"
echo ""

# ─────────────────────────────────────────────
# Helper: Hetzner API request
# ─────────────────────────────────────────────
hetzner_api() {
    local method="$1"
    local endpoint="$2"
    local data="${3:-}"

    local args=(-s -X "$method" \
        -H "Authorization: Bearer ${HETZNER_API_TOKEN}" \
        -H "Content-Type: application/json" \
        "${HETZNER_API}${endpoint}")

    if [[ -n "$data" ]]; then
        args+=(-d "$data")
    fi

    curl "${args[@]}"
}

# ─────────────────────────────────────────────
# Step 1: Create firewall
# Allow only HTTP (80) and HTTPS (443) inbound
# SSH (22) is NOT opened — access only via Tailscale
# ─────────────────────────────────────────────
echo "→ Step 1: Creating firewall '${FIREWALL_NAME}'..."

FIREWALL_RESPONSE=$(hetzner_api POST "/firewalls" "$(cat <<EOF
{
    "name": "${FIREWALL_NAME}",
    "rules": [
        {
            "description": "Allow HTTP",
            "direction": "in",
            "protocol": "tcp",
            "port": "80",
            "source_ips": ["0.0.0.0/0", "::/0"]
        },
        {
            "description": "Allow HTTPS",
            "direction": "in",
            "protocol": "tcp",
            "port": "443",
            "source_ips": ["0.0.0.0/0", "::/0"]
        },
        {
            "description": "Allow ICMP (ping)",
            "direction": "in",
            "protocol": "icmp",
            "source_ips": ["0.0.0.0/0", "::/0"]
        },
        {
            "description": "Allow DNS out",
            "direction": "out",
            "protocol": "tcp",
            "port": "53",
            "destination_ips": ["0.0.0.0/0", "::/0"]
        },
        {
            "description": "Allow DNS out UDP",
            "direction": "out",
            "protocol": "udp",
            "port": "53",
            "destination_ips": ["0.0.0.0/0", "::/0"]
        },
        {
            "description": "Allow HTTP out",
            "direction": "out",
            "protocol": "tcp",
            "port": "80",
            "destination_ips": ["0.0.0.0/0", "::/0"]
        },
        {
            "description": "Allow HTTPS out",
            "direction": "out",
            "protocol": "tcp",
            "port": "443",
            "destination_ips": ["0.0.0.0/0", "::/0"]
        }
    ]
}
EOF
)")

FIREWALL_ID=$(echo "$FIREWALL_RESPONSE" | jq -r '.firewall.id // empty')

if [[ -z "$FIREWALL_ID" ]]; then
    echo "ERROR: Failed to create firewall."
    echo "$FIREWALL_RESPONSE" | jq .
    exit 1
fi
echo "  ✓ Firewall created (ID: ${FIREWALL_ID})"

# ─────────────────────────────────────────────
# Step 2: Generate cloud-init user data
#
# This script runs on first boot and:
#   1. Installs Docker + Docker Compose
#   2. Deploys Ghost blog with MySQL via Docker Compose
#   3. Installs Tailscale and connects with auth key
#   4. Enables Tailscale SSH (replaces OpenSSH for remote access)
#   5. Disables public SSH via sshd config
# ─────────────────────────────────────────────
echo "→ Step 2: Generating cloud-init configuration..."

# Generate secure passwords for MySQL
MYSQL_ROOT_PASSWORD=$(openssl rand -hex 16)
MYSQL_PASSWORD=$(openssl rand -hex 16)

CLOUD_INIT=$(cat <<CLOUDINIT
#cloud-config

package_update: true
package_upgrade: true

packages:
  - apt-transport-https
  - ca-certificates
  - curl
  - gnupg
  - lsb-release

write_files:
  # Docker Compose file for Ghost + MySQL
  - path: /opt/ghost/docker-compose.yml
    permissions: '0644'
    content: |
      version: "3.8"
      services:
        ghost:
          image: ghost:5-alpine
          restart: always
          ports:
            - "80:2368"
          environment:
            url: http://${DOMAIN}
            database__client: mysql
            database__connection__host: mysql
            database__connection__user: ghost
            database__connection__password: ${MYSQL_PASSWORD}
            database__connection__database: ghost
            NODE_ENV: production
          volumes:
            - ghost_content:/var/lib/ghost/content
          depends_on:
            mysql:
              condition: service_healthy

        mysql:
          image: mysql:8.0
          restart: always
          environment:
            MYSQL_ROOT_PASSWORD: ${MYSQL_ROOT_PASSWORD}
            MYSQL_DATABASE: ghost
            MYSQL_USER: ghost
            MYSQL_PASSWORD: ${MYSQL_PASSWORD}
          volumes:
            - mysql_data:/var/lib/mysql
          healthcheck:
            test: ["CMD", "mysqladmin", "ping", "-h", "localhost"]
            interval: 10s
            timeout: 5s
            retries: 5

      volumes:
        ghost_content:
        mysql_data:

  # Script to disable public SSH after Tailscale is ready
  - path: /opt/ghost/disable-public-ssh.sh
    permissions: '0755'
    content: |
      #!/bin/bash
      # Wait for Tailscale to be connected
      echo "Waiting for Tailscale connection..."
      for i in \$(seq 1 60); do
          if tailscale status &>/dev/null; then
              echo "Tailscale connected!"
              break
          fi
          sleep 5
      done

      # Disable OpenSSH on public interface
      # Tailscale SSH (--ssh flag) handles remote access instead
      echo "Disabling public SSH..."
      mkdir -p /etc/ssh/sshd_config.d
      echo "ListenAddress 100.0.0.0" > /etc/ssh/sshd_config.d/tailscale-only.conf
      systemctl restart sshd
      echo "SSH now only accessible via Tailscale network (100.x.x.x)"

runcmd:
  # Install Docker
  - curl -fsSL https://get.docker.com | sh
  - systemctl enable docker
  - systemctl start docker

  # Start Ghost blog
  - cd /opt/ghost && docker compose up -d

  # Install Tailscale
  - curl -fsSL https://tailscale.com/install.sh | sh

  # Connect to Tailscale with auth key and enable SSH
  - tailscale up --auth-key=${TAILSCALE_AUTH_KEY} --hostname=${SERVER_NAME}
  - tailscale set --ssh

  # Disable public SSH — access only through Tailscale from now on
  - /opt/ghost/disable-public-ssh.sh
CLOUDINIT
)

# Base64 encode the cloud-init for Hetzner API
CLOUD_INIT_BASE64=$(echo "$CLOUD_INIT" | base64)

echo "  ✓ Cloud-init generated"

# ─────────────────────────────────────────────
# Step 3: Create the server
# ─────────────────────────────────────────────
echo "→ Step 3: Creating server '${SERVER_NAME}'..."

SERVER_RESPONSE=$(hetzner_api POST "/servers" "$(cat <<EOF
{
    "name": "${SERVER_NAME}",
    "server_type": "${SERVER_TYPE}",
    "image": "${IMAGE}",
    "location": "${LOCATION}",
    "user_data": "$(echo "$CLOUD_INIT")",
    "firewalls": [
        {"firewall": ${FIREWALL_ID}}
    ],
    "labels": {
        "app": "ghost",
        "managed-by": "deploy-script"
    },
    "start_after_create": true
}
EOF
)")

SERVER_ID=$(echo "$SERVER_RESPONSE" | jq -r '.server.id // empty')
SERVER_IPV4=$(echo "$SERVER_RESPONSE" | jq -r '.server.public_net.ipv4.ip // empty')

if [[ -z "$SERVER_ID" ]]; then
    echo "ERROR: Failed to create server."
    echo "$SERVER_RESPONSE" | jq .
    # Cleanup: remove firewall
    echo "Cleaning up firewall..."
    hetzner_api DELETE "/firewalls/${FIREWALL_ID}" > /dev/null
    exit 1
fi

echo "  ✓ Server created (ID: ${SERVER_ID})"
echo "  ✓ Public IP: ${SERVER_IPV4}"

# ─────────────────────────────────────────────
# Step 4: Wait for server to be ready
# ─────────────────────────────────────────────
echo "→ Step 4: Waiting for server to initialize..."
echo "  (cloud-init installs Docker, Ghost, Tailscale — this takes 2-3 minutes)"

for i in $(seq 1 36); do
    STATUS=$(hetzner_api GET "/servers/${SERVER_ID}" | jq -r '.server.status')
    if [[ "$STATUS" == "running" ]]; then
        break
    fi
    sleep 5
done

# Wait extra time for cloud-init to finish
echo "  Waiting for cloud-init to complete..."
sleep 60

# ─────────────────────────────────────────────
# Done!
# ─────────────────────────────────────────────
echo ""
echo "╔══════════════════════════════════════════════╗"
echo "║           Deployment Complete!               ║"
echo "╚══════════════════════════════════════════════╝"
echo ""
echo "  Ghost Blog:"
echo "    URL:        http://${DOMAIN}"
echo "    Public IP:  ${SERVER_IPV4}"
echo "    Admin:      http://${DOMAIN}/ghost"
echo ""
echo "  Server Access (Tailscale only):"
echo "    SSH:        ssh root@${SERVER_NAME}  (via Tailscale network)"
echo "    Or:         ssh root@100.x.x.x       (check Tailscale admin console)"
echo ""
echo "  Public SSH:   BLOCKED (firewall + sshd config)"
echo ""
echo "  Resources:"
echo "    Server ID:   ${SERVER_ID}"
echo "    Firewall ID: ${FIREWALL_ID}"
echo ""
echo "  Next steps:"
echo "    1. Point your DNS (${DOMAIN}) A record to ${SERVER_IPV4}"
echo "    2. Open http://${SERVER_IPV4} to verify Ghost is running"
echo "    3. Go to http://${DOMAIN}/ghost to set up your admin account"
echo "    4. For HTTPS, add Caddy or nginx-proxy to Docker Compose"
echo ""
echo "  To destroy:"
echo "    curl -s -X DELETE -H 'Authorization: Bearer \${HETZNER_API_TOKEN}' ${HETZNER_API}/servers/${SERVER_ID}"
echo "    curl -s -X DELETE -H 'Authorization: Bearer \${HETZNER_API_TOKEN}' ${HETZNER_API}/firewalls/${FIREWALL_ID}"
