# n8n Docker Cloudflared Setup

This setup runs n8n with Postgres, Cloudflared, persistent Docker volumes, file access through `./files`, and a custom n8n image with common npm libraries installed for Code nodes.

## Services

- `n8n`: workflow automation server
- `postgres`: n8n database
- `cloudflared`: Cloudflare quick tunnel for exposing n8n
- custom n8n image: installs `axios`, `lodash`, `zod`, `moment`, `dayjs`, and `uuid`

## Files

- `docker-compose.yml`: service definitions and n8n environment
- `Dockerfile`: custom n8n image with npm packages
- `.env.example`: template configuration
- `.env`: local configuration and secrets, ignored by git
- `files/`: mounted into the n8n container as `/files`

## Configure

Create `.env` from the template, then edit it before first start:

```bash
cp .env.example .env
```

```env
POSTGRES_PASSWORD=change_this_password
N8N_ENCRYPTION_KEY=replace_with_a_long_random_32_plus_char_string

N8N_HOST=localhost
N8N_PROTOCOL=http
WEBHOOK_URL=http://localhost:5678/
```

Use a strong Postgres password and a stable n8n encryption key. Do not rotate `N8N_ENCRYPTION_KEY` after creating credentials unless you have planned the migration.

## Start Automatically

Use the start script to create the Cloudflare quick tunnel, extract its URL, update `.env`, and start n8n with the correct webhook settings:

```bash
./scripts/start.sh
```

The script will print both the local URL and the Cloudflare URL.

## Manual Start

```bash
docker compose up -d --build
docker compose logs -f cloudflared
```

Cloudflared will print an `https://xxxx.trycloudflare.com` URL in the logs.

Update `.env` with that URL:

```env
N8N_HOST=xxxx.trycloudflare.com
N8N_PROTOCOL=https
WEBHOOK_URL=https://xxxx.trycloudflare.com/
```

Then restart:

```bash
docker compose up -d
```

Open n8n at the Cloudflare URL or locally at:

```txt
http://localhost:5678/
```

## File Access

The local `files/` directory is mounted into n8n at `/files`.

n8n is configured with:

```env
N8N_BLOCK_FS_WRITE_ACCESS=false
N8N_RESTRICT_FILE_ACCESS_TO=/files
```

Use `/files` inside workflows when reading or writing files.

## Code Node Modules

The custom image installs:

```txt
axios lodash zod moment dayjs uuid
```

n8n is configured to allow these external modules:

```env
NODE_FUNCTION_ALLOW_EXTERNAL=axios,lodash,zod,moment,dayjs,uuid
```

It also allows these built-in Node.js modules:

```env
NODE_FUNCTION_ALLOW_BUILTIN=fs,path,crypto,http,https,child_process
```

## Production Tunnel

`trycloudflare.com` quick tunnels are intended for development and testing. For long-running n8n usage, use a named Cloudflare Tunnel with your own domain.

Replace the `cloudflared` service in `docker-compose.yml` with:

```yaml
  cloudflared:
    image: cloudflare/cloudflared:latest
    restart: unless-stopped
    command: tunnel --no-autoupdate run --token ${CLOUDFLARE_TUNNEL_TOKEN}
    depends_on:
      - n8n
```

Then update `.env`:

```env
CLOUDFLARE_TUNNEL_TOKEN=your_cloudflare_tunnel_token
N8N_HOST=n8n.yourdomain.com
N8N_PROTOCOL=https
WEBHOOK_URL=https://n8n.yourdomain.com/
```

Restart:

```bash
docker compose up -d
```

## Common Commands

```bash
docker compose ps
docker compose logs -f n8n
docker compose logs -f cloudflared
docker compose restart n8n
docker compose down
docker compose up -d --build
```

To remove containers and persistent data:

```bash
docker compose down -v
```
