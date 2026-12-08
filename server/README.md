# Highscores server - Docker

Run the Neon Stack highscores API in Docker with persistent data on the host and optional Cloudflare Tunnel exposure.

## Layout

| Path | Purpose |
|------|---------|
| `data/appsettings.json` | Runtime config (CORS origins, log levels). Mounted at `/data/appsettings.json` in the container. |
| `data/highscores.json` | Leaderboard storage. Created automatically on first score if missing. |
| `data/challenges.json` | Private challenge board registry (name + locked settings). |
| `.env` | Local secrets and ports (`TUNNEL_TOKEN`, `HIGHSCORES_PORT`, `TZ`). |

Optional starter files:

```bash
cp data/highscores.json.example data/highscores.json
cp data/challenges.json.example data/challenges.json
```

## Quick start (local only)

From `server/`:

```bash
cp .env.example .env
docker compose up -d --build
```

API:

- `GET  http://localhost:5090/api/scores/classic?top=10`
- `GET  http://localhost:5090/api/scores/classic-mobile?top=10`
- `GET  http://localhost:5090/api/scores/hardcore?top=10`
- `GET  http://localhost:5090/api/scores/daily-2026-10-31?top=10`
- `GET  http://localhost:5090/api/scores/hardcore-weekly-2026-W44-mobile?top=10`
- `POST http://localhost:5090/api/scores`
- `POST http://localhost:5090/api/sessions` (log a game start; not stored)
- `POST http://localhost:5090/api/challenges` (create private board)
- `GET  http://localhost:5090/api/challenges/{id}`
- `GET  http://localhost:5090/api/players/scores?name=Alice&top=100` (one name's scores on every board)
- `GET  http://localhost:5090/api/players/scores?name=Alice&mode=classic&top=20` (that name on one board)

The player endpoint matches the sanitized player name, ignoring case, so the same name from another device is included. The `name` query value is percent-encoded: spaces are `%20` (or `+`), and letters such as æ, ø, and å are UTF-8 (`%C3%A6`, `%C3%B8`, `%C3%A5`). Results are highest first. Each row includes its board `modeId` and its rank on that board. Challenge rows also include the board name, family, difficulty, and frozen period. `top` defaults to 500 and cannot exceed 500. `playerId` is still stored on new submits and is not part of the checksum; this list does not use it.

Private challenge score boards use mode ids `c_{token}` / `c_{token}-mobile`. Metadata (custom name, family, difficulty, frozen period) lives in `challenges.json`; scores stay in `highscores.json`. Discord announcements skip `c_*` boards.

Game modes (classic difficulty keeps the legacy ids):

| Mode | Difficulty | Desktop `modeId` | Mobile `modeId` | Seed |
|------|------------|------------------|-----------------|------|
| Classic | Classic (Infinity lock resets) | `classic` | `classic-mobile` | Random each run |
| Classic | Hardcore (no lock resets) | `hardcore` | `hardcore-mobile` | Random each run |
| Daily | Classic | `daily-YYYY-MM-DD` | `daily-YYYY-MM-DD-mobile` | Shared UTC day |
| Daily | Hardcore | `hardcore-daily-YYYY-MM-DD` | `hardcore-daily-YYYY-MM-DD-mobile` | Shared UTC day |
| Weekly | Classic | `weekly-YYYY-Www` | `weekly-YYYY-Www-mobile` | Shared ISO week (Monday UTC) |
| Weekly | Hardcore | `hardcore-weekly-YYYY-Www` | `hardcore-weekly-YYYY-Www-mobile` | Shared ISO week (Monday UTC) |

Each period and difficulty has its own board (desktop and mobile separated). The checksum includes the mode id. Existing classic-difficulty scores stay on the classic / daily / weekly boards.

### Submit body

```json
{
  "modeId": "classic",
  "playerName": "Alice",
  "finalScore": 12345,
  "linesCleared": 42,
  "level": 5,
  "elapsedSeconds": 312.456,
  "checksum": "<sha256 hex>",
  "playerId": "<22-char device id, optional>"
}
```

A score that would rank in the top 10 must include a `replay` object on this same request. Without it the score is rejected. Lower ranks may still omit it and upload later with `POST /api/replays`.

Checksum canonical string (UTF-8, SHA-256, lowercase hex):

```text
modeId|playerName|finalScore|linesCleared|level|elapsedSeconds(F3)|Tetris.Highscores.v1
```

## Discord score announcements

When a score is accepted, the server can post an embed to a Discord channel via webhook.

Configure in `.env`:

```bash
DISCORD_WEBHOOK_URL=https://discord.com/api/webhooks/...
DISCORD_GAME_URL=https://example.com/neon-stack
DISCORD_ANNOUNCE_TOP_RANKS=0
```

Leave `DISCORD_WEBHOOK_URL` empty to disable. Announcements never block score submission.

## Timezone

Score `SubmittedAt` timestamps use the container's OS timezone. Set `TZ` in `.env`:

```bash
TZ=Europe/Amsterdam
```

## Cloudflare Tunnel

Cloudflare Tunnel exposes the API without opening inbound ports. TLS terminates at Cloudflare; `cloudflared` forwards HTTP to the `highscores` container.

The Compose file sets `name: tetris` (and image `tetris-highscores:local`) so this stack does not collide with another game server whose directory also resolves to project name `server` (for example Wolfrender on the same host). If you previously started this stack before `name:` was set, remove the old project once: `docker compose -p server --profile tunnel down`.

### 1. Create a tunnel

1. Open [Cloudflare Zero Trust](https://one.dash.cloudflare.com/) > **Networks** > **Tunnels**.
2. **Create a tunnel** > choose **Cloudflared**.
3. Name the tunnel (for example `tetris-highscores`).
4. Copy the **tunnel token**.

### 2. Configure `.env`

```bash
TUNNEL_TOKEN=eyJhIjoi...
HIGHSCORES_PORT=5090
```

### 3. Start server + tunnel

```bash
docker compose --profile tunnel up -d --build
```

### 4. Add a public hostname

In the tunnel's **Public Hostname** settings:

| Field | Value |
|-------|-------|
| Subdomain | e.g. `tetris-scores` |
| Domain | your Cloudflare zone |
| Type | HTTP |
| URL | `highscores:5090` |

Use the Docker Compose service name (`highscores`), not `localhost`. Both containers share the `tetris-highscores` network.

### 5. CORS

Add your public game URL to `Cors:Origins` in `data/appsettings.json`, then restart:

```bash
docker compose restart highscores
```

The server reloads `/data/appsettings.json` when the file changes. Point the game client's `API_BASE_URL` at the tunnel hostname when ready.

## Operations

```bash
# Logs
docker compose logs -f highscores
docker compose logs -f cloudflared

# Stop
docker compose --profile tunnel down

# Rebuild after code changes
docker compose up -d --build
```

## Notes

- The app listens on HTTP inside the container. Cloudflare handles HTTPS for public clients.
- Forwarded headers (`X-Forwarded-Proto`) are enabled so HTTPS redirection behaves correctly behind the tunnel.
- Keep `data/highscores.json` backed up; it is gitignored by default.
