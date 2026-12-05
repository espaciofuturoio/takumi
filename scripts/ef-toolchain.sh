#!/usr/bin/env bash
# Installs the Rust toolchain the fork's tests need on a host that has none (hel2, a volatile
# server). Idempotent. `--check` only reports what is missing. Same toolchain as EF Release's
# test job (stable, see .github/actions/setup-rust). rules/tooling.md: tools come from a script.
#   bash scripts/ef-toolchain.sh --check
#   bash scripts/ef-toolchain.sh
set -euo pipefail

export PATH="$HOME/.cargo/bin:$HOME/.bun/bin:$PATH"
missing=()
for tool in cargo rustc bun git cc; do
  command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
done

if [ "${1:-}" = "--check" ]; then
  if [ "${#missing[@]}" -eq 0 ]; then
    echo "ok: $(rustc --version), bun $(bun --version)"
    exit 0
  fi
  echo "missing: ${missing[*]}"
  exit 1
fi

if ! command -v cargo >/dev/null 2>&1; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain stable
fi
bash "$0" --check
