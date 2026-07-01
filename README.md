# Windmill + OpenCode AI 工作台部署方案

这是一套面向办公环境的 AI 任务工作台方案：用 Windmill 统一管理定时任务、参数、日志、权限和执行历史，用 OpenCode 执行真正的代码仓库 AI 任务。

## 适用场景

很多公司办公电脑不能安装 Codex，也不允许在个人电脑上长期运行自动化任务，但又希望把 OpenCode 用在这些重复工作里：

- 定时扫描仓库并生成代码巡检报告
- 定时更新 README、接口文档、发布说明
- 失败 CI 的自动分析和修复建议
- 定期升级依赖并生成变更分支
- 从需求系统拉取任务，自动创建代码修改草稿
- 把 AI 任务结果统一沉淀到日志、分支、PR、通知或报表

这套方案把 OpenCode 放在受控的 Linux/服务器执行环境里，办公电脑只通过 Windmill Web UI 配置、触发和查看任务。

## 总体架构

```text
用户浏览器
  ↓
Windmill Web UI
  ↓
Windmill schedule / flow / script
  ↓
OpenCode worker
  ↓
opencode run
  ↓
Git 仓库 / 分支 / 日志 / PR / 通知
```

核心组件：

- Windmill：任务配置、定时调度、执行历史、变量和 Secrets
- OpenCode：实际执行 AI coding agent 任务
- PostgreSQL：Windmill 元数据存储
- Git：克隆仓库、切分支、提交和推送

## 部署路线选择

| 路线 | 适合环境 | 是否拉 Windmill 官方镜像 | 文档 |
|---|---|---:|---|
| Docker Compose 官方镜像 | 服务器能访问 GHCR/Docker Hub | 是 | 本 README |
| Docker Linux 本地构建 | 可以用 Docker，但不能直接拉 Windmill 官方镜像 | 否 | [README-local-build.md](README-local-build.md) |
| Linux 裸机 systemd | 不允许 Docker | 否 | [bare-metal/README-bare-metal.md](bare-metal/README-bare-metal.md) |

如果是生产或长期运行，优先使用 Linux amd64 服务器。Mac Apple Silicon 可以通过 Docker 运行 Windmill 的 `linux/arm64` 官方镜像；裸机 release 目前没有 macOS 可执行文件。

## 路线一：Docker Compose 官方镜像

准备一台 Linux 服务器：

- Ubuntu 22.04/24.04、Debian 12、Rocky Linux 9 或同类发行版
- 2 核 CPU、4 GB 内存起步；任务较多建议 4 核 8 GB
- Docker Engine 和 Docker Compose v2
- 能访问 `ghcr.io`、`registry-1.docker.io`、`npmjs.org`，或已配置代理/镜像缓存

复制项目：

```bash
sudo mkdir -p /opt/ai-workbench
sudo chown -R "$USER:$USER" /opt/ai-workbench
git clone https://github.com/sunyao13/windmill-opencode-workbench.git /opt/ai-workbench/windmill-opencode
cd /opt/ai-workbench/windmill-opencode
```

创建配置：

```bash
cp .env.example .env
openssl rand -hex 24
```

把生成的随机值写入 `.env` 的 `POSTGRES_PASSWORD`。

启动：

```bash
docker compose up -d --build
```

访问：

```text
http://服务器IP:8080
```

常用命令：

```bash
docker compose ps
docker compose logs -f windmill_server
docker compose logs -f windmill_worker
docker compose exec windmill_worker opencode --version
docker compose down
```

## 路线二：Docker Linux 本地构建

适合“可以用 Docker，但不允许直接拉 `ghcr.io/windmill-labs/windmill`”的环境。

入口文档：

[README-local-build.md](README-local-build.md)

核心命令：

```bash
docker compose -f docker-compose.local-build.yml up -d --build
```

这个路线会构建本地镜像：

```text
local/windmill-binary
local/windmill-opencode-binary
```

如果网络受限，需要提前放好：

```text
local-image/assets/windmill-amd64
local-image/assets/opencode-ai.tgz
```

## 路线三：Linux 裸机部署

适合“不允许 Docker”的办公或服务器环境。

入口文档：

[bare-metal/README-bare-metal.md](bare-metal/README-bare-metal.md)

核心命令：

```bash
sudo bare-metal/install-ubuntu-debian.sh
```

它会注册 systemd 服务：

```bash
systemctl status windmill-server
systemctl status windmill-worker-opencode
systemctl status windmill-worker-native
```

## 首次初始化 Windmill

1. 打开 `http://服务器IP:8080`
2. 创建 Windmill 管理员账号
3. 创建 workspace，例如 `ai-workbench`
4. 在 Variables/Secrets 中配置模型和 Git 凭据
5. 创建 Bash script，worker group 选择 `opencode`
6. 配置 schedule 或手动触发

建议放入 Secrets 的值：

```text
OPENAI_API_KEY
ANTHROPIC_API_KEY
GITHUB_TOKEN
HTTP_PROXY
HTTPS_PROXY
```

## OpenCode 任务脚本

在 Windmill 中创建 Bash 脚本，参数可以做成表单字段：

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

/opt/opencode-runner/run-opencode-task.sh
```

推荐参数：

| 参数 | 示例 | 说明 |
|---|---|---|
| `repo_url` | `https://github.com/org/repo.git` | 目标仓库 |
| `base_branch` | `main` | 基础分支 |
| `work_branch` | `ai/weekly-docs` | AI 工作分支 |
| `prompt` | `更新 README 的部署章节` | OpenCode 任务说明 |
| `model` | `openai/gpt-4.1` | 可选模型 |
| `auto_commit` | `false` | 是否自动提交 |
| `auto_push` | `false` | 是否自动推送 |

## Demo 验证

部署后可以先跑一个低风险 demo。

1. 准备一个测试仓库。
2. 在 Windmill 创建脚本，worker group 选择 `opencode`。
3. 关闭 `AUTO_COMMIT` 和 `AUTO_PUSH`。
4. Prompt 示例：

```text
在 README.md 中增加一个标题为 Windmill OpenCode Demo 的章节。
```

执行后检查日志，应看到：

```text
Running: opencode run ...
Git status after OpenCode:
 M README.md
```

确认改动符合预期后，再开启 `AUTO_COMMIT=true`。生产环境建议仍然默认不自动 push，改为人工审核或创建 PR。

## Git 凭据

私有仓库推荐使用 HTTPS token 或 SSH deploy key。

HTTPS 示例：

```text
https://x-access-token:${GITHUB_TOKEN}@github.com/org/repo.git
```

SSH 方式需要把 key 挂载到 worker，并配置 `known_hosts`。生产环境建议拆分权限：

- 只读 token：用于 clone 和分析
- 受控写 token：仅用于白名单任务 push/PR

## 网络和代理

如果服务器在公司网络内，先配置 Docker daemon、npm、Git 或系统代理。Compose 会把 `.env` 中的代理变量传给 OpenCode worker：

```env
HTTP_PROXY=http://proxy.example.com:7890
HTTPS_PROXY=http://proxy.example.com:7890
NO_PROXY=db,windmill_server,localhost,127.0.0.1
```

修改后重启：

```bash
docker compose up -d --build
```

## 安全建议

- 不要把服务直接暴露到公网，放在 VPN、公司网关或反向代理后面。
- 为 Windmill 配置 SSO/OIDC 和 workspace 权限。
- 模型 API Key、Git token 只放在 Windmill Secrets。
- 高风险任务默认只生成报告或工作分支。
- `AUTO_PUSH` 默认保持 `false`。
- 给 worker 设置资源限制，避免长任务影响其他自动化。
- 备份 PostgreSQL、Windmill 配置和任务脚本。

## 故障排查

服务未启动：

```bash
docker compose ps
docker compose logs -f windmill_server
```

OpenCode 不可用：

```bash
docker compose exec windmill_worker opencode --version
docker compose exec windmill_worker git --version
```

GHCR 拉取失败：

```text
Head "https://ghcr.io/v2/windmill-labs/windmill/manifests/main": EOF
```

处理方式：

- 配置 Docker 代理
- 使用公司镜像缓存
- 改用 [Docker Linux 本地构建](README-local-build.md)
- 改用 [Linux 裸机部署](bare-metal/README-bare-metal.md)
