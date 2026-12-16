#!/bin/bash
# Writes mqtee/Resources/licenses.json: the licenses of the crates compiled into the app's Rust core.
# cargo-bundle-licenses reads every target in Cargo.lock (Windows, Android, WASI crates too), so its output is
# filtered to the normal dependencies `cargo tree` resolves for the Apple targets the XCFramework ships.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT="$SCRIPT_DIR/../mqtee/Resources/licenses.json"
APPLE_TARGETS=(aarch64-apple-darwin x86_64-apple-darwin aarch64-apple-ios aarch64-apple-ios-sim)

cd "$SCRIPT_DIR"

shipped="$(
    for target in "${APPLE_TARGETS[@]}"; do
        cargo tree --edges normal --target "$target" --prefix none --format '{p}'
    done | sed -E 's/ \(.*\)$//' | sort -u | jq -R . | jq -s .
)"

bundle="$(mktemp)"
trap 'rm -f "$bundle"' EXIT
cargo bundle-licenses --format json --output "$bundle"

jq --argjson shipped "$shipped" \
    '.third_party_libraries |= map(select(("\(.package_name) v\(.package_version)") as $id | $shipped | index($id)))' \
    "$bundle" > "$OUTPUT"

echo "Wrote $(jq '.third_party_libraries | length' "$OUTPUT") crate licenses to $OUTPUT"
