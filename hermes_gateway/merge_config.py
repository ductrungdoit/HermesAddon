#!/usr/bin/env python3
"""Merge LLM provider settings into the add-on's Hermes config.yaml.

Invoked by run.sh on every start. Idempotent: only touches the keys it owns.
"""
import os
import secrets
import sys
from pathlib import Path

import yaml

KEY_ENV = "HERMES_CUSTOM_MEZON_LLM_API_KEY"

# In the official image the hermes source (with the plugins package) lives at /opt/hermes.
for _p in ("/opt/hermes",):
    if Path(_p).is_dir() and _p not in sys.path:
        sys.path.insert(0, _p)


def _env_list(name: str) -> list[str]:
    raw = os.environ.get(name, "")
    return [item.strip() for item in raw.split(",") if item.strip()]


def _merge_model(cfg: dict) -> None:
    base_url = os.environ.get("LLM_BASE_URL", "").strip()
    model = os.environ.get("LLM_MODEL", "").strip()
    if not base_url or not model:
        print("[hermes] LLM_BASE_URL/LLM_MODEL unset — keeping existing model config", flush=True)
        return

    model_cfg = cfg.get("model")
    if not isinstance(model_cfg, dict):
        model_cfg = {}
    model_cfg.update(
        {
            "default": model,
            "provider": "mezon-llm",
            "base_url": base_url,
            "api_mode": "chat_completions",
            "key_env": KEY_ENV,
        }
    )
    cfg["model"] = model_cfg

    providers = cfg.get("providers")
    if not isinstance(providers, dict):
        providers = {}
    entry = providers.get("mezon-llm")
    if not isinstance(entry, dict):
        entry = {}
    established = entry.get("models")
    models = dict(established) if isinstance(established, dict) else {}
    models[model] = {}
    entry.update(
        {
            "name": "Mezon LLM",
            "base_url": base_url,
            "model": model,
            "key_env": KEY_ENV,
            "discover_models": True,
            "models": models,
        }
    )
    providers["mezon-llm"] = entry
    cfg["providers"] = providers
    print(f"[hermes] model merged: model={model} provider=mezon-llm base={base_url}", flush=True)


def _merge_dashboard(cfg: dict) -> None:
    """Public URL, basic-auth gate and trusted proxies for ``hermes serve``."""
    dashboard = cfg.get("dashboard")
    if not isinstance(dashboard, dict):
        dashboard = {}

    public_url = os.environ.get("DASHBOARD_PUBLIC_URL", "").strip()
    if public_url:
        dashboard["public_url"] = public_url
        print(f"[hermes] dashboard.public_url={public_url}", flush=True)

    proxies = _env_list("TRUSTED_PROXIES")
    if proxies:
        dashboard["trusted_proxies"] = proxies
        print(f"[hermes] dashboard.trusted_proxies={proxies}", flush=True)

    basic = dashboard.get("basic_auth")
    if not isinstance(basic, dict):
        basic = {}
    user = os.environ.get("DASHBOARD_BASIC_AUTH_USER", "").strip()
    password = os.environ.get("DASHBOARD_BASIC_AUTH_PASSWORD", "")
    if user:
        basic["username"] = user
        print(f"[hermes] dashboard.basic_auth.username={user}", flush=True)
    if password:
        # Store the scrypt hash, not the plaintext.
        try:
            from plugins.dashboard_auth.basic import hash_password

            basic["password_hash"] = hash_password(password)
            basic.pop("password", None)
            print("[hermes] dashboard.basic_auth.password_hash updated", flush=True)
        except Exception as exc:  # pragma: no cover - plugin API changed
            print(f"[hermes] WARN: hash_password unavailable ({exc}); storing plaintext", flush=True)
            basic["password"] = password
    if basic.get("username") and not basic.get("secret"):
        basic["secret"] = secrets.token_hex(32)
        print("[hermes] dashboard.basic_auth.secret generated (stable across restarts)", flush=True)
    if basic:
        dashboard["basic_auth"] = basic

    if dashboard:
        cfg["dashboard"] = dashboard


def main() -> int:
    home = Path(os.environ.get("HERMES_HOME", "/data/hermes"))
    cfg_path = home / "config.yaml"

    cfg = {}
    if cfg_path.exists():
        loaded = yaml.safe_load(cfg_path.read_text(encoding="utf-8"))
        if isinstance(loaded, dict):
            cfg = loaded
    else:
        home.mkdir(parents=True, exist_ok=True)

    _merge_model(cfg)
    _merge_dashboard(cfg)

    cfg_path.write_text(
        yaml.safe_dump(cfg, sort_keys=False, allow_unicode=True), encoding="utf-8"
    )
    print("[hermes] config.yaml written", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
