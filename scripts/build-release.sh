#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 3 ]]; then
  echo "usage: $0 VERSION ARCH OUTPUT_DIR" >&2
  exit 2
fi

version="$1"
requested_arch="$2"
output_dir="$3"

if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+([-.+][0-9A-Za-z.-]+)?$ ]]; then
  echo "invalid release version: $version" >&2
  exit 2
fi

if [[ "$requested_arch" != "arm64" ]]; then
  echo "unsupported release architecture: $requested_arch (only arm64 is published)" >&2
  exit 2
fi

expected_machine="arm64"
asset_arch="arm"

actual_machine="$(uname -m)"
if [[ "$actual_machine" != "$expected_machine" ]]; then
  echo "runner architecture mismatch: expected $expected_machine, got $actual_machine" >&2
  exit 1
fi

package_version="$(bun -e 'console.log((await Bun.file("package.json").json()).version)')"
if [[ "$package_version" != "$version" ]]; then
  echo "tag/package version mismatch: tag=$version package.json=$package_version" >&2
  exit 1
fi

mkdir -p "$output_dir"
artifact="$output_dir/proxytop-${version}-darwin-${asset_arch}"
archive="${artifact}.tar.gz"

bun build --compile --outfile="$artifact" src/index.ts
test -x "$artifact"
if [[ -n ${MACOS_RELEASE_ID:-} ]]; then
  codesign --force --timestamp=none --identifier cliecy.proxytop.cli --sign "$MACOS_RELEASE_ID" "$artifact"
  codesign --verify --strict -R="certificate leaf = H\"$MACOS_RELEASE_ID\"" "$artifact"
fi
tar -czf "$archive" -C "$output_dir" "$(basename "$artifact")"
shasum -a 256 "$archive" > "$archive.sha256"

echo "$archive"
echo "$archive.sha256"
