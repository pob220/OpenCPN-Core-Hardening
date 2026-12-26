#!/usr/bin/env bash
set -euo pipefail

platform=${1:?bundle platform required}
bundle_name=${2:?new bundle name required}
previous_sha256=${3:?published bundle checksum required}
routing_commit=${4:?routing revision required}
output_dir=${5:?output directory required}
base_name="OpenCPN-External-Control-Demo-2026-12-04-$platform"

[[ "$previous_sha256" =~ ^[0-9a-f]{64}$ ]]
[[ "$routing_commit" =~ ^[0-9a-f]{40}$ ]]
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
previous_archive="$work_dir/$base_name.tar.gz"
base_url=https://github.com/pob220/OpenCPN-Core-Hardening/releases/download/chart-aware-routing-preview-20260831
curl --fail --location --retry 3 "$base_url/$base_name.tar.gz" --output "$previous_archive"
printf '%s  %s\n' "$previous_sha256" "$previous_archive" | sha256sum --check
tar -xzf "$previous_archive" -C "$work_dir"
mkdir -p "$output_dir"
bundle="$output_dir/$bundle_name"
test ! -e "$bundle"
mv "$work_dir/$base_name" "$bundle"
(cd "$bundle" && sha256sum --check SHA256SUMS)

for plugin in xweather-routing xgrib polar celestial-navigation climatology; do
  target="assets/$plugin-external-control-demo-$platform.tar.gz"
  test -s "$bundle/$target"
  cp "inputs/plugins/$plugin.tar.gz" "$bundle/$target"
done
(
  cd "$bundle"
  sha256sum assets/* > SHA256SUMS
  sha256sum --check SHA256SUMS
)
refresh_commit=$(git rev-parse HEAD)
python3 tools/external-control-demo/refresh-docs.py \
  "$bundle" "$routing_commit" "$refresh_commit" "$previous_sha256"

tar -C "$output_dir" -czf "$output_dir/$bundle_name.tar.gz" "$bundle_name"
(cd "$output_dir" && sha256sum "$bundle_name.tar.gz" > "$bundle_name.tar.gz.sha256")
