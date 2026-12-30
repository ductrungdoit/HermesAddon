#!/usr/bin/env bash
set -euo pipefail

OPTIONS_FILE="/data/options.json"
HERMES_HOME="${HERMES_HOME:-/data/hermes}"
mkdir -p "${HERMES_HOME}"
export HOME="${HOME:-/data}"
export HERMES_HOME

if [[ ! -f "${OPTIONS_FILE}" ]]; then
    echo "[hermes] ERROR: ${OPTIONS_FILE} not found" >&2
    exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
    echo "[hermes] ERROR: jq is required but not installed" >&2
    exit 1
fi

if ! jq -e . "${OPTIONS_FILE}" >/dev/null 2>&1; then
    echo "[hermes] ERROR: ${OPTIONS_FILE} is not valid JSON" >&2
    exit 1
fi

opt() {
    local key="$1" default="${2:-}"
    local value
    value="$(jq -r --arg k "${key}" 'if .[$k] == null then "" else (.[$k] | tostring) end' "${OPTIONS_FILE}")"
    if [[ -z "${value}" ]]; then
        printf '%s' "${default}"
    else
        printf '%s' "${value}"
    fi
}

opt_array_lines() {
    local key="$1"
    jq -r --arg k "${key}" 'if .[$k] == null then empty else .[$k][] | tostring end' "${OPTIONS_FILE}"
}

TELEGRAM_BOT_TOKEN="$(opt telegram_bot_token)"
HA_URL="$(opt ha_url "http://supervisor/core")"
HA_TOKEN="$(opt ha_token)"
HERMES_MODEL="$(opt hermes_model)"
LOG_LEVEL="$(opt log_level "info")"

if [[ -z "${TELEGRAM_BOT_TOKEN}" ]]; then
    echo "[hermes] ERROR: telegram_bot_token option is required" >&2
    exit 1
fi

# Prefer the Supervisor token when available unless a long-lived token was provided
if [[ -z "${HA_TOKEN}" && -n "${SUPERVISOR_TOKEN:-}" ]]; then
    HA_TOKEN="${SUPERVISOR_TOKEN}"
fi
if [[ -z "${HA_TOKEN}" ]]; then
    echo "[hermes] WARN: no ha_token provided and SUPERVISOR_TOKEN unavailable" >&2
fi

# Wire Home Assistant plugin environment variables
if [[ -n "${HA_URL}" ]]; then
    export HASS_URL="${HA_URL}"
fi
if [[ -n "${HA_TOKEN}" ]]; then
    export HASS_TOKEN="${HA_TOKEN}"
fi

export TELEGRAM_BOT_TOKEN
export HA_URL
export HA_TOKEN
export LOG_LEVEL
export HERMES_LOG_LEVEL="${LOG_LEVEL}"
if [[ -n "${HERMES_MODEL}" ]]; then
    export HERMES_MODEL
fi
if [[ -n "${SUPERVISOR_TOKEN:-}" ]]; then
    export SUPERVISOR_TOKEN
fi

ALLOWED_USERS="$(opt_array_lines telegram_allowed_users | paste -sd, - || true)"
if [[ -n "${ALLOWED_USERS}" ]]; then
    export TELEGRAM_ALLOWED_USERS="${ALLOWED_USERS}"
fi

EXTRA_ARGS=()
while IFS= read -r arg; do
    if [[ -n "${arg}" ]]; then
        EXTRA_ARGS+=("${arg}")
    fi
done < <(opt_array_lines extra_args)

if ! command -v hermes >/dev/null 2>&1; then
    echo "[hermes] ERROR: 'hermes' executable not found in PATH" >&2
    exit 1
fi

echo "[hermes] Starting Hermes Agent Gateway (log_level=${LOG_LEVEL})"
exec hermes gateway ${EXTRA_ARGS[@]+"${EXTRA_ARGS[@]}"}
