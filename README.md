# Outline POC

A live demo of [Outline](https://www.getoutline.com/) — a self-hosted, collaborative team knowledge base in the spirit of Notion — running as a **single container** with a managed PostgreSQL, a managed Redis and a [Dex](https://dexidp.io/) login provider.

- **Live demo:** https://outline.poc.ardotconsulting.com
- **Blog post:** https://www.ardotconsulting.com/blog/2026/12/25/self-hosting-outline-replace-notion-with-your-own-team-knowledge-base/
- **Upstream:** https://github.com/outline/outline (Business Source License 1.1; free to self-host, not open source in the OSI sense)

## What the demo does

- Outline has no login of its own: it delegates sign-in to an OIDC provider. The demo signs in through **Dex**, which runs next to the app at https://auth.outline.poc.ardotconsulting.com with a single demo account, `demo@ardotconsulting.com` (the password is generated and stored in Coolify; ask ARDOT for it). The first sign-in creates the team and the account as its admin, so the first visitor cannot take the instance over.
- Write documents in the block editor, nest them in collections, search, comment and share. Uploaded files are kept in `/var/lib/outline/data`, which is mounted as a persistent volume; documents and accounts live in the managed PostgreSQL.
- Email is not configured (no SMTP server in the lab), so invites and notifications by mail don't work; everything else does.

## How it is built

| Piece | Choice | Why |
|-------|--------|-----|
| Image | `outlinewiki/outline:1.14.1` (official, pinned) | Upstream's own image: Node 26, runs as the `nodejs` user, serves on port 3000. Pinned so a redeploy never changes the version under live data. |
| Migrations | run by the app at start | The server applies pending migrations itself before listening (`server/scripts/checkMigrations`), so no separate step is needed. |
| Database | Coolify-managed PostgreSQL (`DATABASE_URL`) | Outline requires PostgreSQL; it has no SQLite mode. |
| Cache / jobs | Coolify-managed Redis (`REDIS_URL`) | Required: `REDIS_URL` is validated as non-empty in `server/env.ts`. |
| Files | `FILE_STORAGE=local` under `/var/lib/outline/data` (Coolify volume) | The image's default is S3, which needs AWS credentials. Local keeps attachments on the volume. |
| Login | Dex (`OIDC_*` set by OpenTofu) | One small container (about 15 MB RAM, capped at 128 MB) with the app as its only client and one static demo user. Keycloak was tried first and needed about 1.5 GB (ardotconsulting/pocs#80). |
| TLS | `FORCE_HTTPS=true` | The app sits behind Coolify's TLS proxy and the OIDC redirect URIs are `https`. |
| Public URL | `URL=https://outline.poc.ardotconsulting.com` | Required: the server exits without it. It is also the base of the OIDC redirect URI. |
| Postgres TLS | `PGSSLMODE=disable` | Outline requires SSL by default; the managed Postgres is reached over Coolify's internal network without it. |

The `Dockerfile` only sets the four environment variables above; the image's own
`CMD ["node", "build/server/index.js"]` starts the server.

## Run it locally

```bash
docker build -t outline-poc .
docker network create outline-net
docker run -d --name outline-postgres --network outline-net \
  -e POSTGRES_USER=poc -e POSTGRES_PASSWORD=poc -e POSTGRES_DB=poc postgres:16
docker run -d --name outline-redis --network outline-net redis:7-alpine
docker run -d --name outline-poc --network outline-net -p 3000:3000 \
  -e URL=http://localhost:3000 \
  -e FORCE_HTTPS=false \
  -e SECRET_KEY="$(openssl rand -hex 32)" \
  -e UTILS_SECRET="$(openssl rand -hex 24)" \
  -e DATABASE_URL=postgres://poc:poc@outline-postgres:5432/poc \
  -e REDIS_URL=redis://outline-redis:6379 \
  -e OIDC_CLIENT_ID=outline \
  -e OIDC_CLIENT_SECRET="$(openssl rand -hex 24)" \
  -e OIDC_AUTH_URI=https://auth.example.com/auth \
  -e OIDC_TOKEN_URI=https://auth.example.com/token \
  -e OIDC_USERINFO_URI=https://auth.example.com/userinfo \
  -v outline-data:/var/lib/outline/data \
  outline-poc
```

Open http://localhost:3000. You are sent to the OIDC provider you configured;
after signing in, Outline creates the team and your admin account. Replace the
three `OIDC_*_URI` values with those of a real provider (any OIDC IdP works).
