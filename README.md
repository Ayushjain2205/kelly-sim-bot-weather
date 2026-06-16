# 🌤 WeatherBet — Polymarket Weather Trading Bot

Automated weather market trading bot for Polymarket. Finds mispriced temperature outcomes using real forecast data from multiple sources across 20+ cities worldwide.

No SDK. No black box. Pure Python.

---

## Versions

### `bot_v1.py` — Base Bot
The foundation. Scans 6 US cities, fetches forecasts from NWS using airport station coordinates, finds matching temperature buckets on Polymarket, and enters trades when the market price is below the entry threshold.

No math, no complexity. Good for understanding how the system works.

### `bot_v2.py` — Full Bot (current)
Everything in v1, plus:
- **20+ cities** across US, Europe, Asia, South America, Oceania
- **3 forecast sources** — ECMWF (global), HRRR/GFS (US), METAR (real-time observations)
- **Expected Value** — skips trades where the math doesn't work
- **Kelly Criterion** — sizes positions based on edge strength
- **Stop-loss + trailing stop** — 20% stop, moves to breakeven at +20%
- **Slippage filter** — skips markets with spread > $0.03
- **Self-calibration** — learns forecast accuracy per city over time
- **Paper trading ledger** — state, trades, markets, and dashboard export in `data/`
- **Accounting tools** — `audit` and `reconcile` CLI commands

---

## How It Works

Polymarket runs markets like "Will the highest temperature in Chicago be between 46–47°F on March 7?" These markets are often mispriced — the forecast says 78% likely but the market is trading at 8 cents.

The bot:
1. Fetches forecasts from ECMWF and HRRR via Open-Meteo (free, no key required)
2. Gets real-time observations from METAR airport stations
3. Finds the matching temperature bucket on Polymarket
4. Calculates Expected Value — only enters if the math is positive
5. Sizes the position using fractional Kelly Criterion
6. Monitors stops every 10 minutes, full scan every hour
7. Auto-resolves markets by querying Polymarket API directly

---

## Why Airport Coordinates Matter

Most bots use city center coordinates. That's wrong.

Every Polymarket weather market resolves on a specific airport station. NYC resolves on LaGuardia (KLGA), Dallas on Love Field (KDAL) — not DFW. The difference between city center and airport can be 3–8°F. On markets with 1–2°F buckets, that's the difference between the right trade and a guaranteed loss.

| City | Station | Airport |
|------|---------|---------|
| NYC | KLGA | LaGuardia |
| Chicago | KORD | O'Hare |
| Miami | KMIA | Miami Intl |
| Dallas | KDAL | Love Field |
| Seattle | KSEA | Sea-Tac |
| Atlanta | KATL | Hartsfield |
| London | EGLC | London City |
| Tokyo | RJTT | Haneda |
| ... | ... | ... |

---

## Installation (local)

```bash
git clone https://github.com/alteregoeth-ai/weatherbot
cd weatherbot
pip install -r requirements.txt

cp config.example.json config.json
# Edit config.json — set vc_key and trading params
```

Get a free Visual Crossing API key at [visualcrossing.com](https://www.visualcrossing.com/) — used to fetch actual temperatures after market resolution.

`config.json` is gitignored (secrets stay local). Use [`config.example.json`](config.example.json) as the template.

---

## Usage (local)

```bash
python3 bot_v2.py              # start the bot — monitor every 10 min, full scan hourly
python3 bot_v2.py status       # balance and open positions
python3 bot_v2.py report       # full breakdown of all resolved markets
python3 bot_v2.py audit        # accounting consistency checks
python3 bot_v2.py reconcile    # fix cash + trades log from disk
```

### Dashboard (local)

The UI is [`sim_dashboard_repost.html`](sim_dashboard_repost.html). It reads `data/dashboard.json` (written by the bot).

**Terminal 1 — bot:**
```bash
python3 bot_v2.py
```

**Terminal 2 — static server:**
```bash
python3 -m http.server 8000
```

Open **http://localhost:8000/sim_dashboard_repost.html**

---

## VPS / Docker (24/7)

For production, run on a VPS with Docker — auto-restart on crash/reboot, watchdog for stuck processes, dashboard via SSH tunnel.

**Full guide:** **[deploy/README.md](deploy/README.md)**

Quick start on the VPS:

```bash
cp config.example.json config.json   # edit vc_key first
docker compose up -d --build
```

Dashboard on your Mac (SSH tunnel):

```bash
ssh -N -L 8000:127.0.0.1:8000 user@YOUR_VPS_IP
# http://localhost:8000/sim_dashboard_repost.html
```

Stop the stack:

```bash
docker compose down
```

---

## Data Storage

| Path | Purpose |
|------|---------|
| `data/state.json` | Cash balance, counters, open position index |
| `data/trades.jsonl` | Append-only trade log (entries + exits) |
| `data/dashboard.json` | Dashboard feed (positions, trades, charts) |
| `data/balance_history.json` | Equity snapshots for charts |
| `data/markets/*.json` | One file per city+date — forecasts, positions, resolution |
| `data/archive/markets/` | Compact resolved markets older than 90 days |

Source of truth for **cash** is market position files; `python3 bot_v2.py reconcile` rebuilds `state.json` and `trades.jsonl` from disk if needed.

---

## APIs Used

| API | Auth | Purpose |
|-----|------|---------|
| Open-Meteo | None | ECMWF + HRRR forecasts |
| Aviation Weather (METAR) | None | Real-time station observations |
| Polymarket Gamma | None | Market data |
| Visual Crossing | Free key | Historical temps for resolution |

---

## Disclaimer

This is not financial advice. Prediction markets carry real risk. Run paper trading thoroughly before committing real capital.
