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


def read_int(path):
    try:
        return int(read(path))
    except (TypeError, ValueError):
        return None


def read_micro_units(path):
    value = read_int(path)
    return value / 1_000_000 if value is not None else None


def battery_metrics(supply_dir='/sys/class/power_supply'):
    batteries = []
    capacities = []
    external_online = []
    for folder in sorted(glob.glob(os.path.join(supply_dir, '*'))):
        if read(folder + '/scope') == 'Device':
            continue
        supply_type = read(folder + '/type')
        if supply_type == 'Battery':
            if read(folder + '/present') == '0':
                continue
            batteries.append((folder, read(folder + '/status')))
            capacity = read_int(folder + '/capacity')
            if capacity is not None and 0 <= capacity <= 100:
                capacities.append(capacity)
        elif supply_type is not None:
            online = read(folder + '/online')
            if online in ('0', '1'):
                external_online.append(online == '1')

    charging_battery = next((folder for folder, status in batteries if status == 'Charging'), None)
    connected = any(external_online) if external_online else charging_battery is not None
    charge = None
    if connected and batteries:
        folder = charging_battery or batteries[0][0]
        charge = battery_charge(folder, charging_battery is not None)
    return {
        'battery': round(sum(capacities) / len(capacities)) if capacities else None,
        'charging': connected and charging_battery is not None,
        'batteryCharge': charge,
    }


def battery_charge(folder, charging):
    voltage = read_micro_units(folder + '/voltage_now')
    if voltage is not None and voltage <= 0:
        voltage = None

    current = power = None
    if charging:
        current = read_micro_units(folder + '/current_now')
        power = read_micro_units(folder + '/power_now')
        # Drivers vary in their sign conventions. Status identifies the direction.
        if current is not None:
            current = abs(current)
        if power is not None:
            power = abs(power)
        if voltage is not None:
            if power is None and current is not None:
                power = voltage * current
            elif current is None and power is not None:
                current = power / voltage
    return {'voltage': voltage, 'current': current, 'power': power}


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
    disk = os.statvfs(os.path.expanduser('~'))
    disk_total, disk_free = disk.f_blocks * disk.f_frsize, disk.f_bavail * disk.f_frsize
    uptime = int(float((read('/proc/uptime') or '0').split()[0]))
    return (total, idle), {'cpu': usage, 'temp': temp, 'memUsed': round((mt-ma)/1048576, 1) if mt else None,
            'memTotal': round(mt/1048576, 1) if mt else None,
            'memPercent': round(100*(mt-ma)/mt) if mt else None,
            'diskFree': round(disk_free/1073741824, 1), 'diskPercent': round(100*(disk_total-disk_free)/disk_total) if disk_total else None,
            'uptimeMinutes': uptime // 60, **battery_metrics()}

if __name__ == '__main__':
    previous = cpu()
    while True:
        time.sleep(1)
        try:
            previous, data = sample(previous)
            print(json.dumps(data, separators=(',', ':')), flush=True)
        except (OSError, ValueError, IndexError, ZeroDivisionError):
            print('{}', flush=True)
