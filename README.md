# Minecraft Bedrock Docker Stack

Runs a Minecraft Bedrock server with Endstone plugin support, nightly backups, and a TLS
proxy with a free, auto-renewing Let's Encrypt certificate (required for iPhone/iPad
players).

The server image includes:

- Endstone 0.11.18, which supports Bedrock Dedicated Server 1.26.71.
- Essentials-MakiTazo, pinned to a specific source commit.
- `/sethome`, `/home`, `/delhome`, and `/back` commands. The plugin also provides `/tpa`,
  `/rtp`, `/spawn`, and scoreboard features.

Endstone currently publishes an x86-64 runtime only, so the server image is built for
`linux/amd64`. The backup and TLS proxy images remain multi-architecture.

Essentials-MakiTazo is a third-party plugin under a non-commercial license. In the pinned
version, `/back` records the last death location, player-facing messages are primarily in
Spanish, and its HUD scoreboard is enabled by default. Review the generated plugin
configuration before treating this image as production-ready.

The image removes the unrelated `/invsee` and `/endersee` commands from the plugin because
the upstream implementation imports an undocumented optional dependency unconditionally
and otherwise prevents the entire plugin from loading.

## Before You Start

- Docker and Docker Compose installed.
- A domain (for example `mc.example.com`) managed in Cloudflare, with an `A` record pointing
  to your server's public IP. Set it to **DNS only** (grey cloud), not proxied.
- A Cloudflare API token: My Profile -> API Tokens -> Create Token -> "Edit zone DNS"
  template -> pick your zone.
- Inbound firewall rules for **TCP 19132**, **UDP 19132** and **UDP 19140-19150**.

## 1. Download the compose file

```bash
mkdir -p minecraft-server && cd minecraft-server
curl -sL https://raw.githubusercontent.com/pechrista/minecraft-docker/master/docker-compose.yaml -o docker-compose.yaml
```

## 2. Create a .env file

```bash
cat > .env <<'EOF'
DOMAIN=mc.example.com
PUBLIC_IP=203.0.113.10
CLOUDFLARE_API_TOKEN=paste-your-token-here
CERTBOT_EMAIL=
EOF
chmod 600 .env
```

| Field | Required | Description |
| --- | --- | --- |
| `DOMAIN` | Yes | Domain players connect to. |
| `PUBLIC_IP` | Yes | Your server's public IP. |
| `CLOUDFLARE_API_TOKEN` | Yes | Lets the proxy prove you own the domain to Let's Encrypt. |
| `CERTBOT_EMAIL` | No | Email for Let's Encrypt account notices. |

## 3. Run

```bash
docker compose up -d && docker compose logs -f
```

The first start downloads the Endstone-supported Bedrock server and gets a certificate
(about a minute). Players join with your `DOMAIN` and port `19132`.

## Server Settings

Any `server.properties` value can be set in the `environment` section of `bedrock-vanilla`
in `docker-compose.yaml`. Uppercase the key, replace `-` with `_`, and prefix it with `MC_`:

```yaml
      - MC_SERVER_NAME=My Server     # server-name
      - MC_GAMEMODE=creative         # gamemode
      - MC_MAX_PLAYERS=20            # max-players
```

Apply changes with `docker compose up -d`. Notes:

- Values are applied on every start and override edits made directly in `server.properties`.
- Removing a variable doesn't reset the setting; set the value you want instead.
- `MC_LEVEL_SEED` only applies when a world is first created. `MC_GAMEMODE` only affects an
  existing world if `MC_FORCE_GAMEMODE=true`.
- Typos add an unused key; check the log for `Adding new key ... check spelling`.

## Endstone upgrades

Endstone and the Bedrock version it supports must be upgraded together. Update
`ENDSTONE_VERSION` in `Dockerfile` only after checking the matching Endstone release notes.
The essentials plugin is also pinned by commit so an upstream change cannot silently alter
the server during an image rebuild.

## Folders

| Folder | Contents |
| --- | --- |
| `./data` | Server files, world and `server.properties`. |
| `./backups` | Backups (daily at 4 AM, last 10 kept). |
| `./letsencrypt` | Certificate. Keep it; Let's Encrypt allows only 5 new certificates per domain per week. |

## Optional: Shell Shortcuts

```bash
curl -sL https://raw.githubusercontent.com/pechrista/minecraft-docker/master/bashrc_functions.sh >> ~/.bashrc
```