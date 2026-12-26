#!/usr/bin/env bash
set -euo pipefail
mkdir -p inputs/plugins
cd inputs
fetch() {
  git init -q "$2"
  git -C "$2" fetch --quiet --depth=1 "https://github.com/$1.git" "$3"
  git -C "$2" checkout --detach FETCH_HEAD
  test "$(git -C "$2" rev-parse HEAD)" = "$3"
  git -C "$2" submodule update --init --recursive
}
case "$1" in
routing)
  fetch pob220/weather_routing_pi xweather_routing_pi 52aeb0f0dd3c795a2fe44e7685c6f7bad688fb61
  sh xweather_routing_pi/ci/install-debian-build-deps.sh
  export CIRCLE_PROJECT_REPONAME=xweather_routing_pi WEATHER_ROUTING_CI_XWEATHER=true
  # The complete preview is exercised on its own hardened host at assembly.
  # Run the upstream unit tests and archive checks up to the stock host build.
  sed '/^bash .*test-linux-installed-host\.sh/,$d' xweather_routing_pi/ci/build-linux-catalogue.sh > catalogue.sh
  grep -q test-catalogue-archive catalogue.sh
  bash catalogue.sh "$PWD/xweather_routing_pi" "$PWD/routing-build"
  cp routing-build/artifacts/"$OCPN_TARGET"/package/*weather_routing_pi-*.tar.gz plugins/xweather-routing.tar.gz
  ;;
forecast)
  fetch pob220/xgrib_pi xgrib_pi 180647569dbd006fceaed19fb79cb39d0f2c8bc7
  git -C xgrib_pi apply "$PWD/../ci/external-control-demo/xgrib-provider-061.patch"
  test "$(git -C xgrib_pi/generator rev-parse HEAD)" = 76843f89c562af2c82ab962d10059bcb218b140f
  sh xgrib_pi/ci/install-debian-build-deps.sh
  xgrib_pi/ci/build-linux-catalogue.sh "$PWD/xgrib_pi" "$PWD/xgrib-build" "$PWD/xgrib-stage" "$PWD/xgrib-artifacts"
  cp xgrib-artifacts/package/*.tar.gz plugins/xgrib.tar.gz
  ;;
companions)
  tools=../ci/external-control-demo
  "$tools/install-debian-build-deps.sh"
  apt-get update
  apt-get install -y --no-install-recommends curl libgtest-dev libglu1-mesa-dev libopengl-dev librsvg2-common libgdk-pixbuf2.0-bin
  fetch rgleason/polar_pi polar_pi 0a382b87e6a139ca821e8858f4f9e94474e0efcf
  cmake -S polar_pi -B polar-build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr/local
  cmake --build polar-build
  DESTDIR="$PWD/stage/polar" cmake --install polar-build
  test -s stage/polar/usr/local/lib/opencpn/libpolar_pi.so
  tar -C stage -czf plugins/polar.tar.gz polar/usr/local
  fetch pob220/climatology_pi climatology_pi d77a0e80930bda0d3e786ca7767b33f9e9f406d4
  "$tools/package-climatology-linux.sh" climatology_pi climate-build plugins/climatology.tar.gz "$EXPECTED_ELF_MACHINE"
  fetch rgleason/celestial_navigation_pi celestial_navigation_pi b572b1823dc4a389a36fc868c65a83190aa700fe
  git -C celestial_navigation_pi apply "$PWD/../ci/external-control-demo/celestial-2919-debian.patch"
  curl -fLsS --retry 3 https://github.com/pob220/celestial_navigation_pi/releases/download/eclipse-data-2026.1/de440s.bsp -o celestial_navigation_pi/eclipse/data/de440s.bsp
  echo 'c1c7feeab882263fc493a9d5a5b2ddd71b54826cdf65d8d17a76126b260a49f2  celestial_navigation_pi/eclipse/data/de440s.bsp' | sha256sum -c
  "$tools/package-celestial-linux.sh" celestial_navigation_pi cel-build plugins/celestial-navigation.tar.gz "$EXPECTED_ELF_MACHINE"
  ;;
*) exit 2;;
esac
sha256sum plugins/*.tar.gz
