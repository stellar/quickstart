#!/usr/bin/env bash
set -eu

cd "$(dirname "$0")/.."

# Load the parser and entry point without the container-only initialization.
entrypoint=$(sed -n '/^function main() {$/,/^}$/p; /^function process_args() {$/,/^}$/p; $p' start)

run_start() {
  bash -e -c '
    validate_before_start() { :; }
    # Skip account key derivation; the parser tests only inspect CLI settings.
    stellar-core() { :; }
    awk() { :; }
    start() {
      printf "%s\n" "$NETWORK" "$ENABLE" "$PROTOCOL_VERSION" \
        "$ENABLE_ASSET_STATS" "$LIMITS" "$CORE_LOG_LEVEL"
    }
    unset NETWORK
    STELLAR_MODE=ephemeral
    script=$1
    shift
    eval "$script"
  ' _ "$entrypoint" "$@"
}

expect_missing_value() {
  local option=$1 output status=0
  output=$(run_start "$@" 2>&1 >/dev/null) || status=$?
  if [[ "$status" != 1 || "$output" != "Error: $option requires a value" ]]; then
    printf 'Expected missing-value error for %s; got status %s, stderr: %s\n' \
      "$option" "$status" "$output" >&2
    exit 1
  fi
}

for option in --enable --protocol-version --enable-asset-stats --limits --core-log-level; do
  expect_missing_value "$option"
  expect_missing_value "$option" --local
  expect_missing_value "$option" '' --local
  expect_missing_value "$option" ''
done

output=$(run_start --enable core,rpc --protocol-version 23 \
  --enable-asset-stats true --limits default --core-log-level info --local)
expected=$(printf '%s\n' local core,rpc 23 true default info)
if [[ "$output" != "$expected" ]]; then
  printf 'Unexpected parsed settings:\n%s\n' "$output" >&2
  exit 1
fi
