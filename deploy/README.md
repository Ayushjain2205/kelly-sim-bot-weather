# WeatherBot — VPS Docker deployment

Run the bot 24/7 on a VPS with auto-restart, a watchdog for stuck processes, and dashboard access via SSH tunnel.

## Architecture

Two Docker containers share a `./data` folder on the host:

```
┌─────────────────────────────────────────────────────────┐
│  VPS                                                    │
│                                                         │
│  ┌──────────────┐     writes      ┌──────────────────┐  │
│  │ bot          │ ──────────────► │ data/            │  │
│  │ bot_v2.py    │                 │  state.json      │  │
│  │              │                 │  dashboard.json  │  │
│  │ monitor 10m  │                 │  trades.jsonl    │  │
│  │ scan 60m     │                 │  markets/*.json  │  │
│  └──────────────┘                 └────────▲─────────┘  │
│         ▲                                │ reads      │
│         │ config.json (host, ro)         │            │
│  ┌──────┴───────┐                 ┌──────┴─────────┐  │
│  │ dashboard    │ ── 127.0.0.1:8000 ──► SSH tunnel │  │
│  │ http.server  │                    to your Mac   │  │
│  └──────────────┘                                       │
└─────────────────────────────────────────────────────────┘
```

| Service | Container | Role |
|---------|-----------|------|
| `bot` | `weatherbot` | Trading loop, exports `data/dashboard.json` every monitor cycle |
| `dashboard` | `weatherbot-dashboard` | Serves `sim_dashboard_repost.html` on **localhost only** |

Both use `restart: unless-stopped` — Docker restarts them after crashes and VPS reboots.

**Recommended VPS:** 1 GB RAM, 1 vCPU, 10+ GB disk (market JSON files grow over time; old resolved markets are archived after 90 days).

## Prerequisites

- Ubuntu 22.04+ (or similar) VPS
- SSH access
- Git

## One-time VPS setup

```bash
# Install Docker
sudo apt update
sudo apt install -y docker.io docker-compose-v2 git python3
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"
# Log out and back in so docker group applies

git clone https://github.com/alteregoeth-ai/weatherbot.git
cd weatherbot

cp config.example.json config.json
nano config.json   # set vc_key and trading params

mkdir -p data
docker compose up -d --build
docker compose ps
```

### Secrets and git

`config.json` contains your API key and is **gitignored**. Never commit it.

If `config.json` was previously tracked in git, remove it from the repo (keep the local file):

```bash
git rm --cached config.json
git commit -m "Stop tracking config.json"
```

## Migrate existing local state

From your Mac (in the local weatherbot folder):

```bash
rsync -avz ./data/ user@YOUR_VPS_IP:~/weatherbot/data/
rsync -avz ./config.json user@YOUR_VPS_IP:~/weatherbot/config.json
ssh user@YOUR_VPS_IP 'cd weatherbot && docker compose restart bot'
```

## View the dashboard (SSH tunnel)

The dashboard listens on `127.0.0.1:8000` on the VPS — not reachable from the public internet.

On your Mac, forward port 8000 through SSH:

```bash
ssh -N -L 8000:127.0.0.1:8000 user@YOUR_VPS_IP
```

Background variant:

```bash
ssh -f -N -L 8000:127.0.0.1:8000 user@YOUR_VPS_IP
```

Open in your browser:

**http://localhost:8000/sim_dashboard_repost.html**

## Watchdog (auto-heal)

Docker `restart: unless-stopped` handles crashes and reboots. The watchdog catches **stuck** bots (process alive but not exporting).

```bash
chmod +x deploy/watchdog.sh
crontab -e
```

Add (replace `YOUR_USER`):

```cron
*/15 * * * * /home/YOUR_USER/weatherbot/deploy/watchdog.sh >> /home/YOUR_USER/weatherbot/data/watchdog.log 2>&1
```

The watchdog restarts the bot if:

- Docker healthcheck is `unhealthy` (`data/dashboard.json` not updated in 20 min), or
- `data/dashboard.json` is older than 25 minutes

Healthcheck script: [`deploy/healthcheck.py`](healthcheck.py)

## Day-to-day operations

```bash
docker compose logs -f bot              # live logs
docker compose logs -f dashboard
docker compose exec bot python3 bot_v2.py status
docker compose exec bot python3 bot_v2.py audit
docker compose exec bot python3 bot_v2.py reconcile
docker compose restart bot              # restart bot only
docker compose down                     # stop everything (data/ persists)
docker compose up -d                    # start again
git pull && docker compose up -d --build   # deploy code updates
```

## Verification

```bash
docker compose ps                                    # both running
docker compose exec bot python3 bot_v2.py audit      # all checks pass
tail -f data/watchdog.log                            # after cron enabled
```

After a VPS reboot, run `docker compose ps` — both services should be `running` without manual steps.

## Optional: firewall

Allow SSH only (dashboard is already localhost-only):

```bash
sudo ufw allow OpenSSH
sudo ufw enable
```

## Troubleshooting

| Problem | Fix |
|---------|-----|
| `config.json` not found | `cp config.example.json config.json` and edit |
| Dashboard empty | Wait for first bot scan (~10 min) or check `docker compose logs bot` |
| Health `unhealthy` during full scan | Normal for long scans; watchdog uses 25 min threshold |
| Permission denied on docker | `sudo usermod -aG docker $USER` and re-login |
| Tunnel works but page won't load | Ensure dashboard container is up: `docker compose ps` |
| Cash looks wrong after crash | `docker compose exec bot python3 bot_v2.py reconcile` |

## Local development

For running without Docker (Mac/Linux laptop), see the main **[README.md](../README.md)** — install, `python3 bot_v2.py`, and local `http.server` instructions.
