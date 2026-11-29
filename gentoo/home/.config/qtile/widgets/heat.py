# CPU load (from /proc/stat deltas) and package temperature: "cpu 12% 54°".
# The sensor is found by name: coretemp's "Package id 0", else the
# x86_pkg_temp thermal zone.

import glob
import os

from .style import ForgePoll, span


def parse_proc_stat(text):
    """First 'cpu ' line of /proc/stat -> (idle, total) jiffies (guest time is already in user)."""
    for line in text.splitlines():
        if line.startswith("cpu "):
            fields = [int(x) for x in line.split()[1:9]]
            idle = fields[3] + fields[4]  # idle + iowait
            return idle, sum(fields)
    raise ValueError("no cpu line in /proc/stat")


def cpu_percent(prev, cur):
    didle, dtotal = cur[0] - prev[0], cur[1] - prev[1]
    if dtotal <= 0:
        return 0
    return round(100 * (dtotal - didle) / dtotal)


def parse_millidegrees(text):
    return round(int(text.strip()) / 1000)


def _read(path):
    with open(path) as f:
        return f.read().strip()


def find_temp_input(hwmon="/sys/class/hwmon", thermal="/sys/class/thermal"):
    for d in sorted(glob.glob(f"{hwmon}/hwmon*")):
        try:
            if _read(f"{d}/name") != "coretemp":
                continue
            for label in sorted(glob.glob(f"{d}/temp*_label")):
                if _read(label).startswith("Package id"):
                    return label[: -len("_label")] + "_input"
        except OSError:
            continue
    for z in sorted(glob.glob(f"{thermal}/thermal_zone*")):
        try:
            if _read(f"{z}/type") == "x86_pkg_temp":
                return f"{z}/temp"
        except OSError:
            continue
    return None


def heat_color(temp, hot, critical, normal, hot_color, critical_color):
    if temp is None:
        return normal
    if temp >= critical:
        return critical_color
    if temp >= hot:
        return hot_color
    return normal


class Heat(ForgePoll):
    defaults = [
        ("update_interval", 3, "Poll interval"),
        ("hot", 80, "Values turn hot_color from this temperature (°C)"),
        ("critical", 95, "Values turn critical_color from this temperature (°C)"),
        ("hot_color", "#e8742a", "Colour when hot"),
        ("critical_color", "#e0584a", "Colour when critical"),
    ]

    def __init__(self, **config):
        ForgePoll.__init__(self, **config)
        self.add_defaults(Heat.defaults)
        self._prev = None
        self._temp_path = None

    def _temp(self):
        if self._temp_path is None or not os.path.exists(self._temp_path):
            self._temp_path = find_temp_input()
        if self._temp_path is None:
            return None
        return parse_millidegrees(_read(self._temp_path))

    def read(self):
        cur = parse_proc_stat(_read("/proc/stat"))
        load = cpu_percent(self._prev, cur) if self._prev else None
        self._prev = cur
        temp = self._temp()
        color = heat_color(temp, self.hot, self.critical, self.value_color,
                           self.hot_color, self.critical_color)
        parts = [span("cpu", self.label_color)]
        if load is not None:
            parts.append(span(f"{load}%", color))
        if temp is not None:
            parts.append(span(f"{temp}°", color))
        return " ".join(parts)
