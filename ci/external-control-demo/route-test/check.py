"""Exercise the installed plugins on an archived NOAA ENC and synthetic winds."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

fixtures = Path(__file__).resolve().parent
app = Path(sys.argv[1]).resolve()
prefix = app / 'usr/local'
work = app / 'route-test'
work.mkdir()
config = work / 'config'
charts = work / 'charts'
profile = work / 'routing'
for directory in (config, charts, profile):
    directory.mkdir()

env = dict(os.environ, HOME=str(work), XDG_CONFIG_HOME=str(work/'xdg-config'),
           XDG_DATA_HOME=str(work/'xdg-data'), XDG_CACHE_HOME=str(work/'xdg-cache'),
           XDG_DATA_DIRS=f'{prefix}/share:/usr/local/share:/usr/share',
           OPENCPN_PREFIX=str(prefix), OPENCPN_PLUGIN_INSTALL_PREFIX=str(prefix),
           OPENCPN_PLUGIN_DIRS=str(prefix/'lib/opencpn'),
           LD_LIBRARY_PATH=str(prefix/'lib/opencpn'),
           OCPN_CHART_SAFETY_GEOMETRY_PROOF='1',
           WR_HEADLESS_ROUTE_TEST='scenario', WR_HEADLESS_TIMEOUT_MS='65000',
           WR_HEADLESS_DATA_DIR=str(profile))
polar = prefix/'share/opencpn/plugins/xweather_routing_pi/data/polars/Example/Test-TWS-0-20+60.pol'
assert polar.is_file(), polar
boat = work/'boat.xml'
boat.write_text(f'<OpenCPNWeatherRoutingBoat version="1.10"><Polar FileName="{polar}" CrossOverPercentage="0"/></OpenCPNWeatherRoutingBoat>')
(config/'opencpn.conf').write_text(f"""[Settings]
NavMessageShown=1
ChartQuilting=0
OpenGL=0
DisableOpenGL=1
[Settings/GlobalState]
AllowArbitrarySystemPlugins=1
[ChartDirectories]
ChartDir1={charts}^
[Canvas]
CanvasConfig=0
[Canvas/CanvasConfig1]
canvasVPLatLon="   47.1502, -123.0040"
canvasVPScale=0.35
canvasInitialdBIndex=0
[PlugIns/libgrib_pi.so]
bEnabled=0
[PlugIns/libxgrib_pi.so]
bEnabled=1
[PlugIns/libxweather_routing_pi.so]
bEnabled=1
[PlugIns/WeatherRouting]
ConfigVersion=152
UseExperimentalChartSafety=1
""")

def run(case, attempt):
    lat, west, east = 47.1502011427, -123.0065063722, -123.0027821592
    if case == 'land':
        lat, west, east = 47.16718718758, -123.0052961338, -123.0030664589
    sea = case == 'sea'
    if sea:
        lat, west, east = 53.4, -5.5, -5.3
    safety = dict(mode='chart', enforce=True, minimumDepthM=100 if case == 'deep' else 2, landMarginNm=0)
    spec = dict(schemaVersion=1, name=case, start=dict(name='West', lat=lat, lon=west),
                end=dict(name='East', lat=lat, lon=east), startTime='2026-09-28T00:00:00Z',
                departureOptimization=dict(enabled=False),
                environment=dict(useGrib=True, useCurrents=False, allowClimatologyFallback=False),
                route=dict(routingEngine='original', boatFile=str(boat), timeStepSeconds=900 if sea else 30,
                           headingStepDegrees=5, maxSwellMeters=0),
                safety=dict(mode='none', enforce=False) if sea else safety)
    input_file = work/'input.json'
    input_file.write_text(json.dumps(spec))
    dest = work/f'{case}-{attempt}.json'
    (profile/'WeatherRoutingConfiguration.xml').write_text('<OpenCPNWeatherRoutingConfiguration version="1.10" creator="test"/>')
    env.update(WR_HEADLESS_SCENARIO=str(input_file), WR_HEADLESS_OUTPUT=str(dest),
               WR_HEADLESS_GRIB_FILE=str(fixtures/('sea.grb' if sea else 'puget.grb')))
    args = [str(prefix/'bin/opencpn'), '--configdir', str(config), '--no_opengl']
    if case in ('water', 'sea') and not attempt:
        args.append('-D')
    log = config/'opencpn.log'
    if log.exists():
        log.rename(work/f'before-{case}-{attempt}.log')
    marker = config/'startcheck.dat'
    if marker.exists():
        marker.replace(work/'previous-exit.dat')
    print('Starting', case, attempt, flush=True)
    try:
        subprocess.run(args, cwd=work, env=env, timeout=105, check=True)
    finally:
        if not dest.exists() and log.exists():
            print(log.read_text(errors='replace')[-4000:])
    session = log.read_text(errors='replace')
    assert 'Full chart-aware safety available' in session
    result = json.loads(dest.read_text())
    assert result['scenario'] == case
    return result, session

def check(case, failure=None):
    for attempt in range(4):
        result, session = run(case, attempt)
        reason = result.get('failureReason', '')
        print(case, result['status'], reason[:340], flush=True)
        if 'waiting for native ENC' not in reason:
            break
        time.sleep(2)
    candidate = result['candidates'][0]
    if failure:
        assert result['status'] == 'failed' and failure in reason
        assert not candidate['route'] and candidate['finalSafety'] == 'fail'
        if case in ('deep', 'land'):
            assert 'US5OLMCB.000' in reason
    else:
        assert result['status'] == 'complete' and candidate['finalSafety'] == 'pass'
        assert len(candidate['route']) >= 2
        if case != 'sea':
            assert re.search(r'WR_VALIDATION_TILE_BATCH .*remaining_missing=0 authoritative_chart=1', session)
            print('Final chart validation passed for', len(candidate['route'])-1, 'legs')

check('sea')
check('missing', 'no chart coverage')
shutil.copyfile(fixtures/'US5OLMCB.000', charts/'US5OLMCB.000')
check('water')
check('deep', 'charted depth 5.4 m is below the configured minimum 100.0 m')
check('land', 'on land')
check('repeat')
print('Chart-aware routing acceptance passed.')
