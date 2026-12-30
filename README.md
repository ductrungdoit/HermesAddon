# Hermes Agent Gateway — Home Assistant Add-on Repository

Home Assistant add-on repository packaging the Nous Research Hermes Agent Gateway (`hermes gateway`), built and published under `ductrungdoit`.

Supported architectures: `aarch64` (Raspberry Pi 5) and `amd64`.

## Add-ons

- **Hermes Agent Gateway** (`hermes_gateway`) — runs `hermes gateway` 24/7 with Telegram and Home Assistant API integration.

## Install

1. Open Home Assistant → **Settings → Add-ons → Add-on Store**.
2. Menu (⋮) → **Repositories** → add:
   ```
   https://github.com/ductrungdoit/HermesAddon
   ```
3. Install **Hermes Agent Gateway**, set your Telegram bot token (and optionally HA token), then start.

See [`hermes_gateway/DOCS.md`](hermes_gateway/DOCS.md) for option details and [`hermes_gateway/CHANGELOG.md`](hermes_gateway/CHANGELOG.md) for version history.

## Images

Images are built by GitHub Actions and pushed to GHCR:

```
ghcr.io/ductrungdoit/hermes-gateway-{arch}:{version}
```

where `{arch}` is `amd64` or `aarch64`. The base image is `nousresearch/hermes-agent:latest`.

## Development

Update `hermes_gateway/config.yaml` `version`, commit to `main`, and the workflow `.github/workflows/publish-addon-image.yml` builds and pushes both architectures automatically.
