# Outline POC — one container (ardotconsulting/pocs, entry "outline").
#
# The official image (BSL 1.1) already runs the database migrations itself at
# start (server/scripts/checkMigrations: pending migrations are applied unless
# --no-migrate) and then serves on port 3000 with
# CMD ["node", "build/server/index.js"]. Nothing else needs to wrap it, so this
# Dockerfile only adds configuration.
#
# Set by OpenTofu on the Coolify app (never in this repo):
#   DATABASE_URL  managed Postgres     REDIS_URL  managed Redis
#   SECRET_KEY, UTILS_SECRET          generated_secrets
#   OIDC_*                           Dex at https://auth.outline.poc.ardotconsulting.com
#
# Uploaded files go to /var/lib/outline/data, the entry's data_path volume.
# Tested with outlinewiki/outline:1.14.1 (released 2026-12-22).
FROM outlinewiki/outline:1.14.1

# Files are kept on the data_path volume rather than in S3 (the image's
# default FILE_STORAGE is "s3", which needs AWS credentials).
ENV FILE_STORAGE=local
# Behind Coolify's TLS proxy: the app is reached over https and the OIDC
# redirect URIs must match what Dex is configured with.
ENV FORCE_HTTPS=true
# Required (env.ts validates it as a URL and exits without it); also the base
# of the OIDC redirect URI and COLLABORATION_URL. Override with -e URL locally.
ENV URL=https://outline.poc.ardotconsulting.com
# The managed Postgres is reached on Coolify's internal network without TLS;
# Outline defaults to requiring SSL and exits otherwise.
ENV PGSSLMODE=disable

# The image runs as the nodejs user (uid 1001) and owns /var/lib/outline/data.
# No files to add, so nothing is copied in; CMD, EXPOSE 3000 and the healthcheck
# come from the base image.
