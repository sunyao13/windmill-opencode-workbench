#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0" >&2
  exit 1
fi

if ! command -v systemctl >/dev/null 2>&1; then
  echo "systemd is required for this installer." >&2
  exit 1
fi

if ! command -v apt-get >/dev/null 2>&1; then
  echo "This installer targets Ubuntu/Debian. See README-bare-metal.md for other Linux distributions." >&2
  exit 1
fi

ARCH="$(uname -m)"
if [[ "${ARCH}" != "x86_64" && "${ARCH}" != "amd64" ]]; then
  echo "This script uses the upstream windmill-amd64 binary. Current arch: ${ARCH}" >&2
  exit 1
fi

APP_USER="${APP_USER:-windmill}"
APP_GROUP="${APP_GROUP:-windmill}"
APP_HOME="${APP_HOME:-/opt/windmill-opencode}"
APP_BIND="${APP_BIND:-0.0.0.0}"
APP_PORT="${APP_PORT:-8080}"
DB_NAME="${DB_NAME:-windmill}"
DB_USER="${DB_USER:-windmill}"
DB_PASSWORD="${DB_PASSWORD:-$(openssl rand -hex 24)}"
PUBLIC_BASE_URL="${PUBLIC_BASE_URL:-http://localhost:${APP_PORT}}"
WINDMILL_VERSION="${WINDMILL_VERSION:-latest}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
  ca-certificates \
  curl \
  git \
  jq \
  nodejs \
  npm \
  openssl \
  postgresql \
  postgresql-client \
  sudo

systemctl enable --now postgresql

if ! getent group "${APP_GROUP}" >/dev/null; then
  groupadd --system "${APP_GROUP}"
fi
if ! id "${APP_USER}" >/dev/null 2>&1; then
  useradd --system --gid "${APP_GROUP}" --home-dir "${APP_HOME}" --shell /usr/sbin/nologin "${APP_USER}"
fi

install -d -o "${APP_USER}" -g "${APP_GROUP}" "${APP_HOME}"
install -d -o "${APP_USER}" -g "${APP_GROUP}" "${APP_HOME}/bin" "${APP_HOME}/scripts" "${APP_HOME}/repos" "${APP_HOME}/logs" "${APP_HOME}/env"

if [[ "${WINDMILL_VERSION}" == "latest" ]]; then
  WINDMILL_URL="$(curl -fsSL https://api.github.com/repos/windmill-labs/windmill/releases/latest | jq -r '.assets[] | select(.name=="windmill-amd64") | .browser_download_url')"
else
  WINDMILL_URL="https://github.com/windmill-labs/windmill/releases/download/${WINDMILL_VERSION}/windmill-amd64"
fi

if [[ -z "${WINDMILL_URL}" || "${WINDMILL_URL}" == "null" ]]; then
  echo "Could not resolve Windmill download URL." >&2
  exit 1
fi

curl -fL "${WINDMILL_URL}" -o "${APP_HOME}/bin/windmill"
chmod 0755 "${APP_HOME}/bin/windmill"
chown "${APP_USER}:${APP_GROUP}" "${APP_HOME}/bin/windmill"

install -m 0755 -o "${APP_USER}" -g "${APP_GROUP}" "${PROJECT_DIR}/scripts/run-opencode-task.sh" "${APP_HOME}/scripts/run-opencode-task.sh"

npm install -g opencode-ai

sudo -u postgres psql -v ON_ERROR_STOP=1 <<SQL
DO \$\$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = '${DB_USER}') THEN
    CREATE ROLE ${DB_USER} LOGIN PASSWORD '${DB_PASSWORD}';
  ELSE
    ALTER ROLE ${DB_USER} WITH LOGIN PASSWORD '${DB_PASSWORD}';
  END IF;
END
\$\$;
SELECT 'CREATE DATABASE ${DB_NAME} OWNER ${DB_USER}'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '${DB_NAME}')\\gexec
GRANT ALL PRIVILEGES ON DATABASE ${DB_NAME} TO ${DB_USER};
SQL

cat >"${APP_HOME}/env/windmill.env" <<EOF
DATABASE_URL=postgres://${DB_USER}:${DB_PASSWORD}@127.0.0.1:5432/${DB_NAME}?sslmode=disable
BASE_URL=${PUBLIC_BASE_URL}
RUST_LOG=info
EOF

cat >"${APP_HOME}/env/windmill-server.env" <<EOF
MODE=server
PORT=${APP_PORT}
ADDR=${APP_BIND}
EOF

cat >"${APP_HOME}/env/windmill-worker-opencode.env" <<EOF
MODE=worker
WORKER_GROUP=opencode
KEEP_JOB_DIR=false
OPENCODE_DISABLE_AUTOUPDATE=true
REPOS_ROOT=${APP_HOME}/repos
EOF

cat >"${APP_HOME}/env/windmill-worker-native.env" <<EOF
MODE=worker
WORKER_GROUP=native
NATIVE_MODE=true
SLEEP_QUEUE=200
EOF

chown -R "${APP_USER}:${APP_GROUP}" "${APP_HOME}/env"
chmod 0640 "${APP_HOME}/env/"*.env

cat >/etc/systemd/system/windmill-server.service <<EOF
[Unit]
Description=Windmill server
After=network-online.target postgresql.service
Wants=network-online.target

[Service]
User=${APP_USER}
Group=${APP_GROUP}
WorkingDirectory=${APP_HOME}
EnvironmentFile=${APP_HOME}/env/windmill.env
EnvironmentFile=${APP_HOME}/env/windmill-server.env
ExecStart=${APP_HOME}/bin/windmill
Restart=always
RestartSec=5
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
EOF

cat >/etc/systemd/system/windmill-worker-opencode.service <<EOF
[Unit]
Description=Windmill OpenCode worker
After=network-online.target postgresql.service windmill-server.service
Wants=network-online.target

[Service]
User=${APP_USER}
Group=${APP_GROUP}
WorkingDirectory=${APP_HOME}
Environment=PATH=/usr/local/bin:/usr/bin:/bin
EnvironmentFile=${APP_HOME}/env/windmill.env
EnvironmentFile=${APP_HOME}/env/windmill-worker-opencode.env
ExecStart=${APP_HOME}/bin/windmill
Restart=always
RestartSec=5
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
EOF

cat >/etc/systemd/system/windmill-worker-native.service <<EOF
[Unit]
Description=Windmill native worker
After=network-online.target postgresql.service windmill-server.service
Wants=network-online.target

[Service]
User=${APP_USER}
Group=${APP_GROUP}
WorkingDirectory=${APP_HOME}
EnvironmentFile=${APP_HOME}/env/windmill.env
EnvironmentFile=${APP_HOME}/env/windmill-worker-native.env
ExecStart=${APP_HOME}/bin/windmill
Restart=always
RestartSec=5
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now windmill-server windmill-worker-opencode windmill-worker-native

echo
echo "Windmill + OpenCode bare-metal deployment completed."
echo "URL: ${PUBLIC_BASE_URL}"
echo "Install dir: ${APP_HOME}"
echo "Database: ${DB_NAME}"
echo
echo "Check status:"
echo "  systemctl status windmill-server"
echo "  systemctl status windmill-worker-opencode"
echo "  journalctl -u windmill-server -f"
