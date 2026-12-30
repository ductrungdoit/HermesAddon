ARG BUILD_FROM=nousresearch/hermes-agent:latest
FROM ${BUILD_FROM}

USER root

# Ensure jq is available for parsing /data/options.json
RUN if command -v apt-get >/dev/null 2>&1; then \
        apt-get update \
        && apt-get install -y --no-install-recommends jq ca-certificates curl \
        && rm -rf /var/lib/apt/lists/*; \
    elif command -v apk >/dev/null 2>&1; then \
        apk add --no-cache jq ca-certificates curl; \
    elif command -v dnf >/dev/null 2>&1; then \
        dnf install -y jq ca-certificates curl \
        && dnf clean all; \
    else \
        echo "No supported package manager found to install jq" >&2; exit 1; \
    fi

COPY run.sh /run.sh
COPY merge_config.py /merge_config.py
RUN chmod 0755 /run.sh

ENTRYPOINT []
CMD ["/run.sh"]
