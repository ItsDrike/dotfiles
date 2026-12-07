#!/usr/bin/env python3
"""Read and control power services without maintaining a separate policy."""
import json
import pathlib
import re
import stat
import subprocess
import sys

UP = 'org.freedesktop.UPower'
DEVICE = UP + '.Device'
PPD = UP + '.PowerProfiles'
PPD_PATH = '/org/freedesktop/UPower/PowerProfiles'
POWER_SUPPLY = pathlib.Path('/sys/class/power_supply')
THRESHOLD_HELPER = '/usr/lib/battery-controls/set-charge-thresholds'


def bus(*args):
    result = subprocess.run(['busctl', '--system', '--json=short', *args], text=True, capture_output=True, check=True)
    return json.loads(result.stdout)['data'] if result.stdout.strip() else None


def get(service, path, interface, name):
    return bus('get-property', service, path, interface, name)


def battery():
    paths = bus('call', UP, '/org/freedesktop/UPower', UP, 'EnumerateDevices')[0]
    for path in paths:
        if get(UP, path, DEVICE, 'Type') == 2 and get(UP, path, DEVICE, 'PowerSupply') and get(UP, path, DEVICE, 'IsPresent'):
            return path
    return None


def hardware_thresholds():
    """Report sysfs attributes only for present physical UPower batteries."""
    batteries = []
    try:
        paths = bus('call', UP, '/org/freedesktop/UPower', UP, 'EnumerateDevices')[0]
    except (subprocess.SubprocessError, KeyError, ValueError, IndexError):
        return batteries
    for path in paths:
        try:
            if not (get(UP, path, DEVICE, 'Type') == 2 and get(UP, path, DEVICE, 'PowerSupply') and get(UP, path, DEVICE, 'IsPresent')):
                continue
            native = get(UP, path, DEVICE, 'NativePath')
            name = pathlib.PurePosixPath(native).name
            if not re.fullmatch(r'[A-Za-z0-9_-]+', name):
                continue
            directory = POWER_SUPPLY / name
            if (directory / 'type').read_text().strip() != 'Battery':
                continue
            entry = {'id': name, 'upowerPath': path, 'identity': None}
            try:
                serial = get(UP, path, DEVICE, 'Serial')
                vendor = get(UP, path, DEVICE, 'Vendor')
                model = get(UP, path, DEVICE, 'Model')
                if all(isinstance(part, str) and part.strip() for part in (vendor, model, serial)):
                    entry['identity'] = json.dumps([vendor, model, serial], ensure_ascii=True)
            except (subprocess.SubprocessError, KeyError, ValueError):
                pass
            for key, attribute in (('start', 'charge_control_start_threshold'), ('end', 'charge_control_end_threshold')):
                file = directory / attribute
                supported = file.is_file()
                value = None
                if supported:
                    try:
                        text = file.read_text().strip()
                        if re.fullmatch(r'[0-9]+', text) and 0 <= int(text) <= 100:
                            value = int(text)
                    except OSError:
                        pass
                try:
                    writable = supported and bool(file.stat().st_mode & stat.S_IWUSR)
                except OSError:
                    writable = False
                entry[key] = {'supported': supported, 'writable': writable, 'value': value}
            batteries.append(entry)
        except (OSError, TypeError, subprocess.SubprocessError, KeyError, ValueError):
            continue
    for entry in batteries:
        if entry['identity'] and sum(other['identity'] == entry['identity'] for other in batteries) != 1:
            entry['identity'] = None
    return batteries


def external_power():
    try:
        paths = bus('call', UP, '/org/freedesktop/UPower', UP, 'EnumerateDevices')[0]
    except (subprocess.SubprocessError, KeyError, ValueError, IndexError):
        return None
    readings = []
    for path in paths:
        try:
            if get(UP, path, DEVICE, 'Type') == 1 and get(UP, path, DEVICE, 'PowerSupply'):
                online = get(UP, path, DEVICE, 'Online')
                readings.append(online if isinstance(online, bool) else None)
        except (subprocess.SubprocessError, KeyError, ValueError):
            readings.append(None)
    if True in readings:
        return True
    return False if readings and all(value is False for value in readings) else None


def snapshot():
    result = {'profiles': [], 'activeProfile': '', 'performanceDegraded': '', 'thresholdSupported': False, 'thresholdEnabled': None, 'cycles': None, 'externalPower': external_power()}
    result['hardwareThresholds'] = hardware_thresholds()
    try:
        result['profiles'] = [p['Profile']['data'] for p in get(PPD, PPD_PATH, PPD, 'Profiles')]
        result['activeProfile'] = get(PPD, PPD_PATH, PPD, 'ActiveProfile')
    except (subprocess.SubprocessError, KeyError, ValueError):
        pass
    try:
        degraded = get(PPD, PPD_PATH, PPD, 'PerformanceDegraded')
        if isinstance(degraded, str):
            result['performanceDegraded'] = degraded
    except (subprocess.SubprocessError, KeyError, ValueError):
        pass
    try:
        path = battery()
        if path:
            result['batteryPath'] = path
            try:
                cycles = get(UP, path, DEVICE, 'ChargeCycles')
                if isinstance(cycles, int) and not isinstance(cycles, bool) and cycles >= 0:
                    result['cycles'] = cycles
            except (subprocess.SubprocessError, KeyError, ValueError):
                pass
            result['thresholdSupported'] = get(UP, path, DEVICE, 'ChargeThresholdSupported')
            if result['thresholdSupported']:
                result['thresholdEnabled'] = get(UP, path, DEVICE, 'ChargeThresholdEnabled')
    except (subprocess.SubprocessError, KeyError, ValueError):
        pass
    return result


def main(args):
    if not args:
        print(json.dumps(snapshot(), allow_nan=False))
    elif len(args) == 2 and args[0] == 'profile':
        if args[1] not in snapshot()['profiles']:
            raise ValueError('Profile is not supported')
        bus('set-property', PPD, PPD_PATH, PPD, 'ActiveProfile', 's', args[1])
    elif len(args) == 2 and args[0] == 'threshold' and args[1] in ('true', 'false'):
        path = battery()
        if not path or not get(UP, path, DEVICE, 'ChargeThresholdSupported'):
            raise ValueError('Charge preservation is not supported')
        bus('call', UP, path, DEVICE, 'EnableChargeThreshold', 'b', args[1])
    elif len(args) == 4 and args[0] == 'hardware-thresholds':
        name, start, end = args[1:]
        if not re.fullmatch(r'[A-Za-z0-9_-]+', name) or any(value != '-' and (not re.fullmatch(r'[0-9]+', value) or int(value) > 100) for value in (start, end)) or (start == '-' and end == '-'):
            raise ValueError('Invalid hardware thresholds')
        subprocess.run(['pkexec', THRESHOLD_HELPER, name, start, end], check=True)
    else:
        raise ValueError('Invalid command')


if __name__ == '__main__':
    try:
        main(sys.argv[1:])
    except (subprocess.SubprocessError, ValueError, KeyError) as error:
        print(getattr(error, 'stderr', None) or str(error), file=sys.stderr)
        sys.exit(1)
