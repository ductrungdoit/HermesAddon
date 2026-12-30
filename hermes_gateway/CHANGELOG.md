# Changelog

## 1.1.0
- Added `homeassistant_api: true` so the Supervisor token can reach the HA Core API.
- Added `llm_base_url`, `llm_model`, `llm_api_key` options; `run.sh` merges them
  into `/data/hermes/config.yaml` (`model.default`, `providers.mezon-llm`) and
  exports `HERMES_CUSTOM_MEZON_LLM_API_KEY` before starting the gateway.
- Default model is `claude-sonnet-5`.

## 1.0.0
- Initial release.
- Runs `hermes gateway` in the foreground using `nousresearch/hermes-agent:latest`.
- Telegram bot and Home Assistant supervisor/long-lived token support.
- Persistent data under `/data/hermes`.
