# Windmill + OpenCode 裸机部署

适用场景：办公环境不允许安装 Docker，也不允许通过 Docker 拉取镜像，但允许在 Linux 主机安装系统包、systemd 服务、PostgreSQL、Node/npm 和 OpenCode。

## 架构

```text
Linux systemd
├── postgresql.service
├── windmill-server.service
├── windmill-worker-native.service
└── windmill-worker-opencode.service
    ├── /opt/windmill-opencode/bin/windmill
    ├── /opt/windmill-opencode/scripts/run-opencode-task.sh
    └── opencode run
```

## Ubuntu/Debian 一键安装

把项目目录复制到 Linux 服务器：

```bash
sudo mkdir -p /opt/ai-workbench
sudo chown -R "$USER:$USER" /opt/ai-workbench
cp -a windmill-opencode /opt/ai-workbench/
cd /opt/ai-workbench/windmill-opencode
```

执行安装：

```bash
sudo bare-metal/install-ubuntu-debian.sh
```

访问：

```text
http://服务器IP:8080
```

自定义端口和外部访问地址：

```bash
sudo APP_PORT=18080 PUBLIC_BASE_URL=http://服务器IP:18080 bare-metal/install-ubuntu-debian.sh
```

## 依赖

脚本会安装：

- PostgreSQL
- curl、git、jq、openssl
- Node.js、npm
- `opencode-ai`
- Windmill `windmill-amd64` release 二进制

如果办公网络不能访问 GitHub/npm，需要先准备内网代理、制品库，或手工下载以下文件：

- `https://github.com/windmill-labs/windmill/releases/latest/download/windmill-amd64`
- npm 包 `opencode-ai`

## 常用命令

```bash
systemctl status windmill-server
systemctl status windmill-worker-opencode
systemctl status windmill-worker-native
journalctl -u windmill-server -f
journalctl -u windmill-worker-opencode -f
```

确认 OpenCode：

```bash
sudo -u windmill env PATH=/usr/local/bin:/usr/bin:/bin opencode --version
```

确认 Windmill：

```bash
/opt/windmill-opencode/bin/windmill --version
```

## Windmill 中创建 OpenCode 任务

新建 Bash 脚本，worker group 选择 `opencode`，脚本内容：

```bash
export REPO_URL="$repo_url"
export REPO_NAME="${repo_name:-}"
export BASE_BRANCH="${base_branch:-main}"
export WORK_BRANCH="${work_branch:-ai/windmill-$(date +%Y%m%d-%H%M%S)}"
export MODEL="${model:-}"
export AGENT="${agent:-}"
export PROMPT="$prompt"
export AUTO_COMMIT="${auto_commit:-false}"
export AUTO_PUSH="${auto_push:-false}"
export GIT_USER_NAME="${git_user_name:-windmill-opencode}"
export GIT_USER_EMAIL="${git_user_email:-windmill-opencode@example.local}"

/opt/windmill-opencode/scripts/run-opencode-task.sh
```

## 国产/企业 Linux 说明

如果不是 Ubuntu/Debian，安装逻辑不变，但系统包命令需要替换：

RHEL/Rocky/Alma/CentOS Stream：

```bash
sudo dnf install -y postgresql-server postgresql nodejs npm git curl jq openssl
sudo postgresql-setup --initdb
sudo systemctl enable --now postgresql
```

麒麟/统信等发行版通常兼容 `apt` 或 `dnf` 之一。先确认：

```bash
cat /etc/os-release
command -v apt-get || command -v dnf || command -v yum
```

然后按脚本中的步骤手工执行：安装依赖、创建 `windmill` 用户、下载 Windmill 二进制、创建 PostgreSQL 数据库、写入 systemd service。

## 升级

```bash
sudo systemctl stop windmill-server windmill-worker-opencode windmill-worker-native
sudo curl -fL https://github.com/windmill-labs/windmill/releases/latest/download/windmill-amd64 -o /opt/windmill-opencode/bin/windmill
sudo chmod 0755 /opt/windmill-opencode/bin/windmill
sudo chown windmill:windmill /opt/windmill-opencode/bin/windmill
sudo npm install -g opencode-ai@latest
sudo systemctl start windmill-server windmill-worker-opencode windmill-worker-native
```

## 安全建议

- 不要把 8080 端口直接暴露到公网。
- 放在公司 VPN、网关或 Nginx 反代后面。
- Git token、模型 API key 放到 Windmill Variables/Secrets。
- 默认任务不要开启 `AUTO_PUSH`，先让任务只生成工作分支或报告。
