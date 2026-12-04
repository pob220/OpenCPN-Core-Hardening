#!/usr/bin/env bash
set -euo pipefail

platform=${1:?bundle platform required}
bundle_name=${2:?new bundle name required}
previous_sha256=${3:?published bundle checksum required}
routing_commit=${4:?routing revision required}
output_dir=${5:?output directory required}
base_name="OpenCPN-External-Control-Demo-2026-11-25-$platform"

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

routing_archive="assets/xweather-routing-external-control-demo-$platform.tar.gz"
test -f "$bundle/$routing_archive"
cp inputs/plugins/xweather.tar.gz "$bundle/$routing_archive"
(
  cd "$bundle"
  sha256sum "$routing_archive" > "$work_dir/routing.sha256"
  awk -v archive="$routing_archive" -v checksum="$(cat "$work_dir/routing.sha256")" \
    '$2 == archive { print checksum; next } { print }' SHA256SUMS > "$work_dir/SHA256SUMS"
  mv "$work_dir/SHA256SUMS" SHA256SUMS
  sha256sum --check SHA256SUMS
)

refresh_commit=$(git rev-parse HEAD)
python3 - "$bundle" "$routing_commit" "$refresh_commit" "$previous_sha256" <<'PYTHON'
from pathlib import Path
import re
import sys

bundle, routing_commit, refresh_commit, previous_sha256 = sys.argv[1:]
root = Path(bundle)
manifest = root / "COMPONENTS.md"
content, replacements = re.subn(
    r"^\| xWeatherRouting 1\.44\.3 chart-aware provider \| .*$",
    f"| xWeatherRouting 1.48.7 chart-aware provider | `{routing_commit}` |",
    manifest.read_text(), flags=re.MULTILINE,
)
assert replacements == 1
manifest.write_text(
    content + f"\nRouting refresh and qualification revision: `{refresh_commit}`.\n"
    f"The previous bundle had SHA-256 `{previous_sha256}`.\n"
)

readme = root / "README.md"
content = readme.read_text().replace(
    "This 25 November refresh includes xWeatherRouting 1.44.3, xGRIB 0.4.6 and\n"
    "Generator 0.4.0, and updates the modified o-charts provider and its official\n"
    "licensed helper/runtime to 2.2.5.",
    "The December refresh updates xWeatherRouting to 1.48.7. The bundle includes\n"
    "xGRIB 0.4.6, Generator 0.4.0 and the modified o-charts provider with its\n"
    "official 2.2.5 licensed helper/runtime.",
)
start = content.index("Meridian is a new independent routing method")
end = content.index("All methods apply the full requested shoreline buffer", start)
content = content[:start] + (
    "Fresh profiles enable all routing methods for Auto and All, and saved\n"
    "selections are remembered. Reset restores the 120-degree default for max\n"
    "diverted course. A passage duration limit is optional. Cowboy can replay\n"
    "candidate routes across a GRIB-to-Climatology wind handoff and applies the\n"
    "same final validation.\n"
) + content[end:]
assert "1.44.3" not in content
readme.write_text(content)

guide = root / "docs/CHART-AWARE-ROUTING-PREVIEW.md"
content = guide.read_text().replace(
    "## Current refresh — 25 November 2026, xWeatherRouting 1.44.3",
    "## Current refresh — 4 December 2026, xWeatherRouting 1.48.7",
).replace(
    "The current package combines the chart-aware preview host with xWeatherRouting\n"
    "1.44.3 and the o-charts 2.2.5 provider,",
    "The current package combines the chart-aware preview host with xWeatherRouting\n"
    "1.48.7 and the o-charts 2.2.5 provider,",
)
content = content.replace(
    "Meridian can be selected on its own or enabled separately in Auto and All,\n"
    "after Atlas. It starts unticked. Test it with the same GRIB, polar, departure,",
    "Meridian can be selected on its own. Fresh profiles enable it alongside\n"
    "the other methods in Auto and All. Test with the same GRIB, polar, departure,",
)
assert "## Current refresh — 4 December 2026, xWeatherRouting 1.48.7" in content
guide.write_text(content)
PYTHON

tar -C "$output_dir" -czf "$output_dir/$bundle_name.tar.gz" "$bundle_name"
(cd "$output_dir" && sha256sum "$bundle_name.tar.gz" > "$bundle_name.tar.gz.sha256")
