"""Read the bar's local metrics without contacting or changing system services."""

import json
from pathlib import Path
import sys
import time

PROC = Path("/proc")
SYS = Path("/sys/class")
INTERVAL = 5


def read(path):
    try:
        return path.read_text().strip()
    except OSError:
        return ""


def integer(path):
    try:
        return int(read(path))
    except ValueError:
        return None


def percentage(value, maximum):
    if value is None or maximum is None or maximum <= 0 or value < 0:
        return None
    return max(0, min(100, round(100 * value / maximum)))


def micro_units(source, name):
    value = integer(source / name)
    return value / 1_000_000 if value is not None and value >= 0 else None


def battery():
    supplies = sorted((SYS / "power_supply").glob("*"))
    ac = any(
        read(source / "type") in ("Mains", "USB", "USB_C", "USB_PD")
        and read(source / "online") == "1"
        for source in supplies
    )
    for source in supplies:
        if (read(source / "type") != "Battery" or read(source / "present") == "0"
                or read(source / "scope") == "Device"):
            continue
        level = percentage(integer(source / "capacity"), 100)
        if level is not None:
            modes = read(source / "charge_types").split()
            mode = next((m[1:-1] for m in modes if m.startswith("[") and m.endswith("]")), "")
            return {
                "level": level, "status": read(source / "status"), "external": ac,
                "watts": micro_units(source, "power_now"),
                "volts": micro_units(source, "voltage_now"),
                "energy": micro_units(source, "energy_now"),
                "full": micro_units(source, "energy_full"),
                "cycles": integer(source / "cycle_count"),
                "chargeMode": mode.replace("_", " "),
            }
    return None


def network():
    # Physical links avoid reporting a bridge or VPN tunnel as the uplink.
    links = {
        device.name: "wifi" if (device / "wireless").is_dir() else "ethernet"
        for device in (SYS / "net").glob("*")
        if (device / "device").exists() and read(device / "operstate") == "up"
    }
    routes = []
    for line in read(PROC / "net/route").splitlines()[1:]:
        fields = line.split()
        if len(fields) >= 8 and fields[0] in links and fields[1] == fields[7] == "00000000":
            try:
                if int(fields[3], 16) & 1:
                    routes.append((int(fields[6]), fields[0]))
            except ValueError:
                continue
    for line in read(PROC / "net/ipv6_route").splitlines():
        fields = line.split()
        if len(fields) == 10 and fields[-1] in links and fields[0:2] == ["0" * 32, "00"]:
            try:
                if int(fields[8], 16) & 1:
                    routes.append((int(fields[5], 16), fields[-1]))
            except ValueError:
                continue
    if routes:
        _, name = min(routes)
        return {"kind": links[name], "name": name, "defaultRoute": True}
    if links:
        name = sorted(links)[0]
        return {"kind": links[name], "name": name, "defaultRoute": False}
    return {"kind": "", "name": "", "defaultRoute": False}


def bluetooth():
    switches = [switch for switch in (SYS / "rfkill").glob("*")
                if read(switch / "type") == "bluetooth"]
    states = [(read(switch / "soft"), read(switch / "hard")) for switch in switches]
    if ("0", "0") in states:
        # rfkill alone only tells us the radio is unblocked. hci0 is exposed
        # while BlueZ reports a powered-down controller as well.
        return "Unblocked"
    if states and all("1" in state for state in states):
        return "Blocked"
    if states or any((SYS / "bluetooth").glob("hci*")):
        return "Unknown"
    return ""


def brightness():
    for device in sorted((SYS / "backlight").glob("*")):
        current = integer(device / "actual_brightness")
        if current is None:
            current = integer(device / "brightness")
        level = percentage(current, integer(device / "max_brightness"))
        if level is not None:
            return level
    return None


def cpu_times():
    rows = read(PROC / "stat").splitlines()
    fields = rows[0].split() if rows else []
    if len(fields) < 6 or fields[0] != "cpu":
        return None
    try:
        # The guest columns are already included in user/nice.
        ticks = [int(value) for value in fields[1:9]]
    except ValueError:
        return None
    return sum(ticks), sum(ticks[3:5])


def cpu_usage(previous, current):
    if previous is None or current is None:
        return None
    elapsed = current[0] - previous[0]
    idle = current[1] - previous[1]
    if idle < 0 or idle > elapsed:
        return None
    return percentage(elapsed - idle, elapsed)


def memory_usage():
    counts = {}
    for line in read(PROC / "meminfo").splitlines():
        key, _, value = line.partition(":")
        if key in ("MemTotal", "MemAvailable"):
            try:
                counts[key] = int(value.split()[0])
            except (IndexError, ValueError):
                continue
    if len(counts) != 2:
        return None
    return percentage(counts["MemTotal"] - counts["MemAvailable"], counts["MemTotal"])


def main():
    if len(sys.argv) != 1:
        raise SystemExit("metrics.py does not accept arguments")
    previous = None
    try:
        while True:
            current = cpu_times()
            print(json.dumps({
                "battery": battery(),
                "network": network(),
                "bluetooth": bluetooth(),
                "brightness": brightness(),
                "cpu": cpu_usage(previous, current),
                "memory": memory_usage(),
            }), flush=True)
            delay = 1 if current is not None and previous is None else INTERVAL
            previous = current
            time.sleep(delay)
    except BrokenPipeError:
        sys.stdout.close()


if __name__ == "__main__":
    main()
