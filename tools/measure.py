"""Sample local desktop PSS and CPU use over ten seconds. No window contents."""
import collections
import os
from pathlib import Path
import statistics
import time

groups = {
    'Niri': ('niri', 'niri-session'),
    'Waybar': ('waybar',),
    'Wallpaper': ('swaybg','orbit-wall'),
    'Mako': ('mako',),
    'Network tray': ('nm-applet',),
    'Clipboard': ('wl-paste','cliphist'),
    'XWayland': ('Xwayland','xwayland-satell'),
    'Input': ('fcitx5','msime-linux-onl'),
    'Portal': ('xdg-desktop-por','xdg-permission-'),
    'Audio': ('pipewire','pipewire-pulse','wireplumber'),
    'Files': ('gvfsd','gvfsd-metadata','gvfs-udisks2-vo','gvfs-gphoto2-vo','gvfs-mtp-volume'),
    'Access': ('at-spi2-registr','at-spi-bus-laun'),
}
lookup = {n:g for g, names in groups.items() for n in names}
def sample():
    timestamp = time.monotonic()
    cpus = [int(i) for i in Path('/proc/stat').read_text().splitlines()[0].split()[1:9]]
    ticks = {}
    sizes = collections.Counter()
    for p in Path('/proc').glob('[0-9]*'):
        try:
            if p.stat().st_uid != os.getuid(): continue
            group = lookup.get((p/'comm').read_text().strip())
            if not group: continue
            info = (p/'stat').read_text().rsplit(')',1)[1].split()
            ticks[(p.name, info[19], group)] = int(info[11])+int(info[12])
            rollup = (p/'smaps_rollup').read_text().splitlines()
            sizes[group] += int(next(row for row in rollup if row.startswith('Pss:')).split()[1])/1024
        except (FileNotFoundError,ProcessLookupError): continue
    return timestamp,cpus,ticks,sizes

if __name__ == '__main__':
    start,total,t0,mem = sample()
    samples = [mem]
    if 'Niri' not in mem:
        raise SystemExit('Please run inside the Niri desktop session.')
    for i in range(1,6):
        time.sleep(max(0, start + i*2 - time.monotonic()))
        stop,last,t1,mem=sample()
        samples.append(mem)
    cpu=collections.Counter()
    for key in t1.keys() & t0.keys():
        cpu[key[-1]] += (t1[key]-t0[key])*100/os.sysconf('SC_CLK_TCK')/(stop-start)
    delta=[a-b for a,b in zip(last,total)]
    print('10s PSS (MiB), CPU (% one core, % system)')
    def report(name, subset):
        used = statistics.mean(sum(s[g] for g in subset) for s in samples)
        pct = sum(cpu[g] for g in subset)
        print(f'{name:16} {used:7.1f}  {pct:6.2f}  {pct/os.cpu_count():6.3f}')
    for key in groups:
        report(key, [key])
    report('Desktop core',list(groups)[:6])
    report('Desktop total',list(groups))
    print(f'System CPU: {100*(1-(delta[3]+delta[4])/sum(delta)):.2f}%')
