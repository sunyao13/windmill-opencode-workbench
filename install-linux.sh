#!/usr/bin/env bash
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${APP_DIR}"

if ! command -v docker >/dev/null 2>&1; then
  echo "docker is not installed. Install Docker Engine first, then rerun this script." >&2
  echo "Ubuntu/Debian quick path:" >&2
  echo "  curl -fsSL https://get.docker.com | sudo sh" >&2
  echo "  sudo usermod -aG docker \$USER" >&2
  exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
  echo "docker compose plugin is not available. Install Docker Compose v2 first." >&2
  exit 1
fi

if [[ ! -f .env ]]; then
  if command -v openssl >/dev/null 2>&1; then
    password="$(openssl rand -hex 24)"
  else
    password="$(date +%s | sha256sum | awk '{print $1}')"
  fi

  cp .env.example .env
  sed -i.bak "s/^POSTGRES_PASSWORD=.*/POSTGRES_PASSWORD=${password}/" .env
  rm -f .env.bak
  echo "Created .env with a generated POSTGRES_PASSWORD."
fi

mkdir -p repos data
chmod +x scripts/run-opencode-task.sh

echo "Validating compose configuration..."
docker compose config >/tmp/windmill-opencode.compose.yml

echo "Starting Windmill + OpenCode..."
docker compose up -d --build

echo
echo "Deployment started."
echo "Open: $(grep '^PUBLIC_BASE_URL=' .env | cut -d= -f2-)"
echo
echo "Useful commands:"
echo "  docker compose ps"
echo "  docker compose logs -f windmill_server"
echo "  docker compose logs -f windmill_worker"
echo "  docker compose exec windmill_worker opencode --version"
