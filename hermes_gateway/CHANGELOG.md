# Changelog

## 1.2.0
- Added `hermes_serve` (default `true`): `run.sh` starts `hermes serve --host
  <serve_host> --port <serve_port> --skip-build` alongside `hermes
  gateway`, so the Hermes desktop app connects directly to the gateway host.
- New options: `serve_host`, `serve_port`, `dashboard_public_url`,
  `dashboard_basic_auth_user`, `dashboard_basic_auth_password`,
  `trusted_proxies`; port `9119/tcp` is mapped on the host for Cloudflare Tunnel.
- `merge_config.py` now merges `dashboard.public_url`,
  `dashboard.trusted_proxies` and `dashboard.basic_auth` (scrypt
  `password_hash` plus a persisted session `secret`) into
  `/data/hermes/config.yaml`. The plaintext password is never written to disk.
- Mapped `addon_config:rw` and `share:rw` to copy existing Hermes data over Samba.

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
