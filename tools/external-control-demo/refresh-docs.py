"""Refresh the installed documentation while preserving historical test reports."""
from pathlib import Path
import sys

folder, routing, revision, previous = sys.argv[1:]
root = Path(folder)
celestial = 'b572b1823dc4a389a36fc868c65a83190aa700fe'
components = {
    'xGRIB': ('xGRIB 0.6.1', 'pob220/xgrib_pi at 180647569dbd006fceaed19fb79cb39d0f2c8bc7 with ci/external-control-demo/xgrib-provider-061.patch and Generator 0.4.1 at 76843f89c562af2c82ab962d10059bcb218b140f'),
    'xWeatherRouting': ('xWeatherRouting 1.52.6 chart-aware provider', f'pob220/weather_routing_pi at {routing}'),
    'Upgraded Climatology': ('Climatology 2.0.6 with dataset 2026.2', 'pob220/climatology_pi at d77a0e80930bda0d3e786ca7767b33f9e9f406d4'),
    'Polar plug-in': ('Polar 1.2.42', 'rgleason/polar_pi at 0a382b87e6a139ca821e8858f4f9e94474e0efcf'),
    'Upgraded Celestial': ('Celestial Navigation', f'2.9.19.0 at {celestial} from rgleason/celestial_navigation_pi with ci/external-control-demo/celestial-2919-debian.patch'),
}
path = root / 'COMPONENTS.md'
lines = path.read_text().split('\nRouting refresh and qualification revision:')[0].splitlines()
for prefix, (name, pin) in components.items():
    index, = [i for i, line in enumerate(lines) if line.startswith('| ' + prefix)]
    lines[index] = f'| {name} | {pin} |'
lines.extend(['', f'Plugin refresh and qualification revision `{revision}`.',
              f'The 4 December 2026 base archive had SHA-256 `{previous}`.',
              'The file SHA256SUMS lists the checksums for all bundled packages.'])
path.write_text('\n'.join(lines)+'\n')

def update(text):
    for old, new in [('1.48.7','1.52.6'), ('0.4.6','0.6.1'), ('Generator 0.4.0','Generator 0.4.1'),
                     ('Climatology 2.0.3','Climatology 2.0.6'), ('Polar 1.2.38','Polar 1.2.42'),
                     ('2.9.12','2.9.19'), ('4 December 2026','26 December 2026')]:
        text=text.replace(old,new)
    return text

for name in ['README.md','PLUGIN-INVENTORY.md','CELESTIAL-ECLIPSE-DATA.md','docs/CHART-AWARE-ROUTING-PREVIEW.md']:
    path = root/name
    text, marker, history = path.read_text().partition('## Qualified reference run')
    text = update(text)
    text = text.replace('dataset 2026.2, Polar,','dataset 2026.2, Polar 1.2.42,')
    text = text.replace('libhdf5-hl-100 libnetcdf19', 'libhdf5-hl-100 libjsoncpp25 libnetcdf19')
    text = text.replace('The December refresh', 'The 26 December refresh')
    text = text.replace('| xGRIB |', '| xGRIB 0.6.1 |').replace('| xWeatherRouting |','| xWeatherRouting 1.52.6 |')
    text = text.replace('the current qualified companion versions', 'the bundled companion versions')
    text = text.replace('remain the bundled companion versions', 'are the bundled companion versions')
    text = text.replace('pob220/celestial_navigation_pi/tree/', 'rgleason/celestial_navigation_pi/tree/')
    text = text.replace('pob220/celestial_navigation_pi/blob/', 'rgleason/celestial_navigation_pi/blob/')
    text = text.replace('cdb7ed4e46a1cb9373c30eb449011e0bac19eae8',celestial)
    text = text.replace('The\npreviously qualified Debian future-UTC and lunar-fixture compatibility fixes\nare retained on the pinned preview branch.', 'See CELESTIAL-ECLIPSE-DATA.md for optional data.')
    path.write_text(text+marker+history)
