ARG UBUNTU_IMAGE=ubuntu:22.04
FROM --platform=linux/amd64 ${UBUNTU_IMAGE}

ARG WINDMILL_VERSION=v1.744.0
ARG WINDMILL_URL=https://github.com/windmill-labs/windmill/releases/download/${WINDMILL_VERSION}/windmill-amd64

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates curl git jq openssh-client \
  && apt-get clean \
  && rm -rf /var/lib/apt/lists/*

COPY local-image/assets/ /tmp/assets/
RUN if [ -s /tmp/assets/windmill-amd64 ]; then \
      cp /tmp/assets/windmill-amd64 /usr/local/bin/windmill; \
    else \
      curl -fL --retry 5 --retry-delay 5 "${WINDMILL_URL}" -o /usr/local/bin/windmill; \
    fi \
  && chmod 0755 /usr/local/bin/windmill \
  && rm -rf /tmp/assets

RUN groupadd --system windmill \
  && useradd --system --gid windmill --home-dir /home/windmill --create-home --shell /usr/sbin/nologin windmill \
  && mkdir -p /tmp/windmill/logs /tmp/windmill/cache /workspace/repos \
  && chown -R windmill:windmill /tmp/windmill /workspace /home/windmill

USER windmill
WORKDIR /home/windmill
EXPOSE 8000

ENTRYPOINT ["/usr/local/bin/windmill"]
