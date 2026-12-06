#!/usr/bin/env python3
import glob
import json
import os
import time


def read(path):
    try:
        with open(path, encoding='utf-8') as f:
            return f.read().strip()
    except (OSError, ValueError):
        return None


def cpu():
    fields = read('/proc/stat').splitlines()[0].split()[1:]
    values = [int(x) for x in fields[:8]]
    return sum(values), values[3] + values[4]


def sample(previous):
    total, idle = cpu()
    dt, di = total - previous[0], idle - previous[1]
    usage = max(0, min(100, round(100 * (dt - di) / dt))) if dt > 0 else None
    mem = {}
    for line in (read('/proc/meminfo') or '').splitlines():
        key, value = line.split(':', 1)
        if key in ('MemTotal', 'MemAvailable'):
            mem[key] = int(value.split()[0])
    mt, ma = mem.get('MemTotal', 0), mem.get('MemAvailable', 0)
    temp = None
    for folder in glob.glob('/sys/class/hwmon/hwmon*'):
        if read(folder + '/name') not in ('k10temp', 'coretemp', 'zenpower'):
            continue
        for path in sorted(glob.glob(folder + '/temp[0-9]*_input')):
            try:
                value = int(read(path)) / 1000
                if -20 <= value <= 150:
                    temp = round(value)
                    break
            except (TypeError, ValueError):
                pass
        if temp is not None:
            break
    batteries = []
    for folder in glob.glob('/sys/class/power_supply/*'):
        if read(folder + '/type') == 'Battery':
            try:
                capacity = int(read(folder + '/capacity'))
                if 0 <= capacity <= 100:
                    batteries.append((capacity, read(folder + '/status') or 'Unknown'))
            except (TypeError, ValueError):
                pass
    disk = os.statvfs(os.path.expanduser('~'))
    disk_total, disk_free = disk.f_blocks * disk.f_frsize, disk.f_bavail * disk.f_frsize
    uptime = int(float((read('/proc/uptime') or '0').split()[0]))
    return (total, idle), {'cpu': usage, 'temp': temp, 'memUsed': round((mt-ma)/1048576, 1) if mt else None,
            'memTotal': round(mt/1048576, 1) if mt else None,
            'memPercent': round(100*(mt-ma)/mt) if mt else None,
            'battery': round(sum(x[0] for x in batteries)/len(batteries)) if batteries else None,
            'charging': any(x[1] == 'Charging' for x in batteries),
            'diskFree': round(disk_free/1073741824, 1), 'diskPercent': round(100*(disk_total-disk_free)/disk_total) if disk_total else None,
            'uptimeMinutes': uptime // 60}

previous = cpu()
while True:
    time.sleep(3)
    try:
        previous, data = sample(previous)
        print(json.dumps(data, separators=(',', ':')), flush=True)
    except (OSError, ValueError, IndexError, ZeroDivisionError):
        print('{}', flush=True)
