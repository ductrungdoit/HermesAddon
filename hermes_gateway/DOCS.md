# Hermes Agent Gateway

Runs `hermes gateway` 24/7 on Home Assistant OS (Raspberry Pi 5 `aarch64` and PC `amd64`), with Telegram and Home Assistant API integration.

Since 1.2.0 the add-on also runs `hermes serve` (the headless JSON-RPC/WebSocket
backend the Hermes desktop app connects to), so the app on a MacBook or PC talks
directly to this gateway. Publish port 9119 through a Cloudflare Tunnel — do
**not** use the Home Assistant ingress panel for this.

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

## Desktop backend (`hermes serve`)

| Option | Required | Description |
| --- | --- | --- |
| `hermes_serve` | no | Run `hermes serve` next to the gateway (default `true`). Set `false` for gateway-only. |
| `serve_host` | no | Bind address for `hermes serve` (default `0.0.0.0`). |
| `serve_port` | no | Bind port for `hermes serve`, mapped on the host (default `9119`). |
| `dashboard_public_url` | no | Public URL the server advertises, e.g. `https://hermes.example.com`. |
| `dashboard_basic_auth_user` | no | Username for the web/dashboard login gate. |
| `dashboard_basic_auth_password` | no | Password for that login. Hashed to scrypt on start; the plaintext is never written to `config.yaml`. |
| `trusted_proxies` | no | CIDRs allowed to set `X-Forwarded-*` headers (default Supervisor + LAN ranges). |

`run.sh` also merges `dashboard.public_url`, `dashboard.trusted_proxies` and
`dashboard.basic_auth.{username,password_hash,secret}`. The password is hashed
with the plugin's `hash_password()` (scrypt); the session-signing `secret` is
generated once and kept, so logins survive restarts.

`hermes serve` binds a non-loopback address, where the auth gate is mandatory:
with `dashboard_basic_auth_user` empty the server refuses the public bind.

## Cloudflare Tunnel

Point a public hostname at the add-on's host IP, port `9119`:

```
Type: HTTP   URL: http://<ha-host>:9119
```

Put the same hostname in `dashboard_public_url`. Add the Cloudflare tunnel CIDRs
(and the Docker bridge) to `trusted_proxies` when the tunnel runs as another
add-on on the same host.

Protect it with **Cloudflare Access using a Service Token** (Service Auth
policy). An identity-based (email/Google) policy answers the WebSocket upgrade
with a `302` to the Cloudflare login page, so the desktop app cannot connect
automatically. The service token's `CF-Access-Client-Id` /
`CF-Access-Client-Secret` headers live in the desktop app's header store
(encrypted at rest), never in this add-on's options.

## Data persistence

All state is stored under `/data` (`/data/hermes` as `HERMES_HOME`), so configuration and sessions survive restarts and upgrades. `/addon_config` and `/share` are mapped read-write so Hermes data can be copied in over Samba instead of rebuilt.

## Support

Issues: https://github.com/ductrungdoit/HermesAddon/issues
