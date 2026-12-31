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
LLM_BASE_URL="$(opt llm_base_url)"
LLM_MODEL="$(opt llm_model)"
LLM_API_KEY="$(opt llm_api_key)"
LOG_LEVEL="$(opt log_level "info")"

# The LLM model option is the default model for the gateway
if [[ -z "${HERMES_MODEL}" && -n "${LLM_MODEL}" ]]; then
    HERMES_MODEL="${LLM_MODEL}"
fi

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

# --- hermes serve (native desktop app / Cloudflare Tunnel) ---
HERMES_SERVE="$(opt hermes_serve)"
if [[ -z "${HERMES_SERVE}" ]]; then
    HERMES_SERVE="true"
fi
SERVE_HOST="$(opt serve_host "0.0.0.0")"
SERVE_PORT="$(opt serve_port "9119")"
DASHBOARD_PUBLIC_URL="$(opt dashboard_public_url)"
DASHBOARD_BASIC_AUTH_USER="$(opt dashboard_basic_auth_user)"
DASHBOARD_BASIC_AUTH_PASSWORD="$(opt dashboard_basic_auth_password)"
TRUSTED_PROXIES="$(opt_array_lines trusted_proxies | paste -sd, - || true)"

if [[ -n "${DASHBOARD_PUBLIC_URL}" ]]; then
    export DASHBOARD_PUBLIC_URL
fi
if [[ -n "${DASHBOARD_BASIC_AUTH_USER}" ]]; then
    export DASHBOARD_BASIC_AUTH_USER
fi
if [[ -n "${DASHBOARD_BASIC_AUTH_PASSWORD}" ]]; then
    export DASHBOARD_BASIC_AUTH_PASSWORD
fi
if [[ -n "${TRUSTED_PROXIES}" ]]; then
    export TRUSTED_PROXIES
fi

# Wire the custom LLM provider (Mezon) into the Hermes config and environment
if [[ -n "${LLM_BASE_URL}" ]]; then
    export LLM_BASE_URL
fi
if [[ -n "${LLM_MODEL}" ]]; then
    export LLM_MODEL
fi
if [[ -n "${LLM_API_KEY}" ]]; then
    export HERMES_CUSTOM_MEZON_LLM_API_KEY="${LLM_API_KEY}"
fi
if [[ -n "${LLM_BASE_URL}" || -n "${DASHBOARD_PUBLIC_URL}" || -n "${DASHBOARD_BASIC_AUTH_USER}" ]]; then
    if command -v python >/dev/null 2>&1; then
        python /merge_config.py || echo "[hermes] WARN: merge_config.py failed" >&2
    elif command -v python3 >/dev/null 2>&1; then
        python3 /merge_config.py || echo "[hermes] WARN: merge_config.py failed" >&2
    else
        echo "[hermes] WARN: no python interpreter found for merge_config.py" >&2
    fi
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

# `hermes serve` and `hermes gateway` both run the left-core plugin migration on
# startup. Started together they race on the shared install lock: the first one
# installs the plugin, the other gives up and reports "another Hermes process is
# still installing plugins, so the 'homeassistant' plugin was not installed now".
# Install it once, alone, before either process starts.
preinstall_plugins() {
    local name="homeassistant"
    if [[ -d "${HERMES_HOME}/plugins/${name}" ]]; then
        echo "[hermes] Plugin ${name} already installed"
        return 0
    fi
    local log="/tmp/plugin-${name}-install.log"
    local attempt
    for attempt in 1 2; do
        echo "[hermes] Installing plugin ${name} (attempt ${attempt})"
        if timeout 240 hermes plugins install "${name}" --yes-deps --enable >"${log}" 2>&1; then
            echo "[hermes] Plugin ${name} installed"
            return 0
        fi
        if [[ -d "${HERMES_HOME}/plugins/${name}" ]]; then
            echo "[hermes] Plugin ${name} present after attempt ${attempt}"
            return 0
        fi
        echo "[hermes] WARN: plugin ${name} install attempt ${attempt} failed" >&2
        tail -n 5 "${log}" >&2 || true
        if grep -q "unrecognized arguments\|invalid choice" "${log}" 2>/dev/null; then
            echo "[hermes] WARN: this hermes build has no 'plugins install --yes-deps'; skipping pre-install" >&2
            return 0
        fi
        sleep 5
    done
    echo "[hermes] WARN: could not pre-install plugin ${name}; the gateway will retry on its own" >&2
    return 0
}

preinstall_plugins

# Drop stale kept notices about the plugin we just guaranteed (they would
# otherwise be claimed again on the next chat turn and re-shown as a warning).
clear_stale_plugin_notice() {
    local name="homeassistant"
    local notice_file="${HERMES_HOME}/cache/left-core-notices.jsonl"
    if [[ -d "${HERMES_HOME}/plugins/${name}" && -f "${notice_file}" ]]; then
        grep -v "${name}" "${notice_file}" > "${notice_file}.tmp" 2>/dev/null || true
        mv -f "${notice_file}.tmp" "${notice_file}" 2>/dev/null || true
        echo "[hermes] Cleared stale plugin notices for ${name}"
    fi
}

clear_stale_plugin_notice

SERVE_PID=""
if [[ "${HERMES_SERVE}" == "true" ]]; then
    echo "[hermes] Starting hermes serve on ${SERVE_HOST}:${SERVE_PORT}"
    hermes serve --host "${SERVE_HOST}" --port "${SERVE_PORT}" --skip-build &
    SERVE_PID=$!
    trap 'if [[ -n "${SERVE_PID}" ]]; then kill "${SERVE_PID}" 2>/dev/null || true; fi' TERM INT
else
    echo "[hermes] hermes_serve disabled; gateway only"
fi

exec hermes gateway ${EXTRA_ARGS[@]+"${EXTRA_ARGS[@]}"}
