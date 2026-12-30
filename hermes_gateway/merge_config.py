#!/usr/bin/env python3
"""Merge LLM provider settings into the add-on's Hermes config.yaml.

Invoked by run.sh on every start. Idempotent: only touches the keys it owns.
"""
import os
import sys
from pathlib import Path

import yaml

KEY_ENV = "HERMES_CUSTOM_MEZON_LLM_API_KEY"


def main() -> int:
    home = Path(os.environ.get("HERMES_HOME", "/data/hermes"))
    cfg_path = home / "config.yaml"
    base_url = os.environ.get("LLM_BASE_URL", "").strip()
    model = os.environ.get("LLM_MODEL", "").strip()
    if not base_url or not model:
        print("[hermes] LLM_BASE_URL/LLM_MODEL unset — keeping existing config", flush=True)
        return 0

    cfg = {}
    if cfg_path.exists():
        loaded = yaml.safe_load(cfg_path.read_text(encoding="utf-8"))
        if isinstance(loaded, dict):
            cfg = loaded
    else:
        home.mkdir(parents=True, exist_ok=True)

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

    cfg_path.write_text(
        yaml.safe_dump(cfg, sort_keys=False, allow_unicode=True), encoding="utf-8"
    )
    print(f"[hermes] config merged: model={model} provider=mezon-llm base={base_url}", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
