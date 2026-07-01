ARG WM_IMAGE=ghcr.io/windmill-labs/windmill:main
FROM ${WM_IMAGE}

USER root

RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    jq \
    nodejs \
    npm \
    openssh-client \
  && npm install -g opencode-ai \
  && npm cache clean --force \
  && apt-get clean \
  && rm -rf /var/lib/apt/lists/*

RUN mkdir -p /workspace/repos /home/windmill/.local/share/opencode \
  && chown -R windmill:windmill /workspace /home/windmill

USER windmill

ENV OPENCODE_DISABLE_AUTOUPDATE=true
ENV PATH="/home/windmill/.npm-global/bin:${PATH}"
