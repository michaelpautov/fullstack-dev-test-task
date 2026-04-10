# Ghost Blog — One-Click Deploy to Hetzner VPS

Deploy a Ghost blog platform on a Hetzner Cloud VPS with **no public SSH access** — server management only through Tailscale tunnel.

## Architecture

```
┌─────────────────────────────────────────────────┐
│                   Internet                       │
│                                                  │
│   Users ──── HTTP/HTTPS ────┐                    │
│                             │                    │
│   Admin ──── Tailscale ─────┤                    │
│              (tunnel)       │                    │
└─────────────────────────────┤────────────────────┘
                              │
┌─────────────────────────────▼────────────────────┐
│              Hetzner VPS (cx22)                   │
│                                                   │
│   ┌──────────────────────────────────────────┐   │
│   │  Hetzner Firewall                        │   │
│   │  ✓ Allow: 80 (HTTP), 443 (HTTPS), ICMP   │   │
│   │  ✗ Block: 22 (SSH) — not in rules        │   │
│   └──────────────────────────────────────────┘   │
│                                                   │
│   ┌──────────────────┐  ┌─────────────────────┐  │
│   │  Ghost (Docker)  │  │  Tailscale daemon   │  │
│   │  Port 2368→80    │  │  SSH via 100.x.x.x  │  │
│   └────────┬─────────┘  └─────────────────────┘  │
│            │                                      │
│   ┌────────▼─────────┐                            │
│   │  MySQL (Docker)  │                            │
│   │  Data persisted  │                            │
│   └──────────────────┘                            │
└───────────────────────────────────────────────────┘
```

## Prerequisites

1. **Hetzner Cloud account** + API Token
   - Go to https://console.hetzner.cloud
   - Select your project → Security → API Tokens → Generate API Token (Read & Write)

2. **Tailscale account** + Auth Key
   - Go to https://login.tailscale.com/admin/settings/keys
   - Generate auth key: reusable, pre-approved, no expiry recommended for servers

3. **Local tools**: `curl`, `jq`, `openssl` (pre-installed on macOS/Linux)

## Usage

```bash
# Set required credentials
export HETZNER_API_TOKEN="your-hetzner-api-token"
export TAILSCALE_AUTH_KEY="tskey-auth-xxxxxxxxxxxxx"

# Deploy with defaults (cx22, fsn1, blog.example.com)
./deploy-ghost.sh

# Deploy with custom settings
./deploy-ghost.sh --domain myblog.com --location nbg1 --server-type cx32
```

## What the Script Does

| Step | Action | Details |
|------|--------|---------|
| 1 | Create Firewall | Allow only HTTP (80), HTTPS (443), ICMP inbound. SSH (22) is NOT opened |
| 2 | Generate cloud-init | Docker, Ghost+MySQL compose, Tailscale install, disable public SSH |
| 3 | Create Server | Ubuntu 24.04, attach firewall, pass cloud-init as user-data |
| 4 | Wait for init | Cloud-init installs everything on first boot (~2-3 min) |

## Security Model

### Why no public SSH?

Traditional SSH exposes port 22 to the entire internet — bots constantly scan and bruteforce it. Our approach:

1. **Hetzner Firewall** — port 22 is not in allow-rules, so it's blocked at network level before reaching the server
2. **sshd reconfigured** — after Tailscale connects, OpenSSH is reconfigured to listen only on Tailscale's interface (100.x.x.x)
3. **Tailscale SSH** — `tailscale set --ssh` enables Tailscale's built-in SSH, which uses Tailscale identity for auth (no passwords, no keys to manage)

### How to access the server

```bash
# Install Tailscale on your local machine first: https://tailscale.com/download
# Then SSH via Tailscale hostname:
ssh root@ghost-blog

# Or via Tailscale IP (find in admin console):
ssh root@100.x.y.z
```

## Configuration Options

| Flag | Default | Description |
|------|---------|-------------|
| `--domain` | `blog.example.com` | Ghost blog URL |
| `--location` | `fsn1` | Hetzner datacenter (fsn1, nbg1, hel1, ash, hil) |
| `--server-type` | `cx22` | Server type (cx22: 2vCPU/4GB ~€4/mo) |
| `--name` | `ghost-blog` | Server and Tailscale hostname |

## After Deployment

1. **Point DNS**: Create an A record for your domain pointing to the server's public IP
2. **Verify**: Open `http://<server-ip>` — you should see the Ghost blog
3. **Setup admin**: Go to `http://<domain>/ghost` to create your admin account
4. **Add HTTPS**: For production, add Caddy or nginx-proxy with Let's Encrypt to the Docker Compose

## Cleanup

```bash
# Delete server
curl -s -X DELETE \
  -H "Authorization: Bearer ${HETZNER_API_TOKEN}" \
  https://api.hetzner.cloud/v1/servers/<SERVER_ID>

# Delete firewall
curl -s -X DELETE \
  -H "Authorization: Bearer ${HETZNER_API_TOKEN}" \
  https://api.hetzner.cloud/v1/firewalls/<FIREWALL_ID>

# Remove device from Tailscale admin console
```

## Cost

- **cx22** (2 vCPU, 4GB RAM, 40GB SSD): ~€4.35/month
- **cx32** (4 vCPU, 8GB RAM, 80GB SSD): ~€7.45/month
- Tailscale: free for personal use (up to 100 devices)
