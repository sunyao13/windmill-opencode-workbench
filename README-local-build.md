# Docker Linux 本地构建部署

这个方案用于“可以使用 Docker Linux 环境，但不直接拉取 Windmill 官方镜像”的场景。

它不会使用：

```text
ghcr.io/windmill-labs/windmill
```

而是从 `ubuntu:22.04` 构建本地镜像：

```text
local/windmill-binary
local/windmill-opencode-binary
```

## 架构

```text
docker-compose.local-build.yml
├── postgres:16-alpine
├── local/windmill-binary           # Windmill server/native worker
└── local/windmill-opencode-binary  # Windmill worker + opencode-ai
```

## 在线构建

要求 Docker build 阶段能访问：

- Ubuntu apt 源
- GitHub release: `windmill-amd64`
- npm registry: `opencode-ai`

执行：

```bash
cd /opt/ai-workbench/windmill-opencode
cp .env.example .env
# 编辑 POSTGRES_PASSWORD
docker compose -f docker-compose.local-build.yml up -d --build
```

访问：

```text
http://服务器IP:8080
```

## 离线构建

如果 GitHub/npm 不可访问，提前准备文件：

```text
local-image/assets/windmill-amd64
local-image/assets/opencode-ai.tgz
```

并确保 Docker 本地已经有 amd64 Linux 基础镜像：

```bash
docker image inspect ubuntu:22.04 --format '{{.Architecture}}/{{.Os}}'
```

输出应为：

```text
amd64/linux
```

如果办公环境不能访问 Docker Hub，需要由可联网机器提前导出：

```bash
docker pull --platform linux/amd64 ubuntu:22.04
docker save ubuntu:22.04 -o ubuntu-22.04-amd64.tar
```

再在办公环境导入：

```bash
docker load -i ubuntu-22.04-amd64.tar
```

下载 Windmill：

```bash
curl -fL https://github.com/windmill-labs/windmill/releases/download/v1.744.0/windmill-amd64 \
  -o local-image/assets/windmill-amd64
chmod +x local-image/assets/windmill-amd64
```

打包 OpenCode npm 包：

```bash
npm pack opencode-ai --pack-destination local-image/assets
mv local-image/assets/opencode-ai-*.tgz local-image/assets/opencode-ai.tgz
```

然后构建：

```bash
docker compose -f docker-compose.local-build.yml up -d --build
```

## 完全不拉 Windmill 官方镜像

本方案不会使用 `ghcr.io/windmill-labs/windmill`。但 Docker 构建仍然需要一个 Linux 基础镜像，例如 `ubuntu:22.04`。如果连基础镜像也不能在线拉取，就必须用 `docker save` / `docker load` 离线导入基础镜像。

## Apple Silicon / arm64 注意

Windmill release 当前使用 `windmill-amd64`，Compose 已设置：

```yaml
platform: linux/amd64
```

在 arm64 Docker 上需要启用 amd64 emulation。性能会低于原生 Linux amd64。生产环境建议使用 Linux amd64 服务器。

## 验证

```bash
docker compose -f docker-compose.local-build.yml ps
docker compose -f docker-compose.local-build.yml logs -f windmill_server
docker compose -f docker-compose.local-build.yml exec windmill_worker_opencode opencode --version
```

在 Windmill 创建 Bash 脚本时，worker group 选择：

```text
opencode
```

脚本内容参考主 README 的 `Windmill Bash 脚本示例`。
