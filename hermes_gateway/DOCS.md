# Hermes Agent Gateway

Runs `hermes gateway` 24/7 on Home Assistant OS (Raspberry Pi 5 `aarch64` and PC `amd64`), with Telegram and Home Assistant API integration.

## Installation

1. In Home Assistant, go to **Settings → Add-ons → Add-on Store**.
2. Open the three-dot menu and choose **Repositories**.
3. Add `https://github.com/ductrungdoit/HermesAddon`.
4. Find **Hermes Agent Gateway** and install it.
5. Configure options (see below) and start the add-on.

## Configuration

| Option | Required | Description |
| --- | --- | --- |
| `telegram_bot_token` | yes | Bot token for the dedicated gateway bot (do not reuse another gateway's token). |
| `telegram_allowed_users` | no | List of Telegram user IDs allowed to interact with the bot. |
| `ha_url` | no | Home Assistant API base URL. Defaults to `http://supervisor/core`. |
| `ha_token` | no | Long-lived HA access token. If empty, the Supervisor token is used automatically. |
| `hermes_model` | no | Model override passed to Hermes via `HERMES_MODEL`. Defaults to `llm_model`. |
| `llm_base_url` | no | OpenAI-compatible LLM endpoint (default `https://llm.mrdnd.dev/v1`). |
| `llm_model` | no | Model name for that endpoint (default `claude-sonnet-5`). |
| `llm_api_key` | yes | API key for the LLM endpoint; exported as `HERMES_CUSTOM_MEZON_LLM_API_KEY`. |
| `log_level` | no | `debug`, `info`, `warning`, or `error` (default `info`). |
| `extra_args` | no | Extra CLI arguments appended to `hermes gateway`. |
| `auto_update` | no | Reserved add-on flag. |

On every start `run.sh` merges these options into `/data/hermes/config.yaml`
(`model.default`, `model.provider: mezon-llm`, `providers.mezon-llm`) before
launching `hermes gateway`.

## Data persistence

All state is stored under `/data` (`/data/hermes` as `HERMES_HOME`), so configuration and sessions survive restarts and upgrades.

## Support

Issues: https://github.com/ductrungdoit/HermesAddon/issues
