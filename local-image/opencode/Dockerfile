ARG WINDMILL_VERSION=v1.744.0
FROM --platform=linux/amd64 local/windmill-binary:${WINDMILL_VERSION}

USER root

RUN apt-get update \
  && apt-get install -y --no-install-recommends nodejs npm \
  && apt-get clean \
  && rm -rf /var/lib/apt/lists/*

COPY local-image/assets/ /tmp/assets/
RUN if [ -s /tmp/assets/opencode-ai.tgz ]; then \
      npm install -g /tmp/assets/opencode-ai.tgz; \
    else \
      npm install -g opencode-ai; \
    fi \
  && npm cache clean --force \
  && rm -rf /tmp/assets

USER windmill

ENV OPENCODE_DISABLE_AUTOUPDATE=true
