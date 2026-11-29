# Portage progress from /var/log/emerge.log: "emerge 14/78 kitty" while a
# build runs, nothing when idle. The log is root:portage 0660, so the user
# must be in the portage group; without access the widget stays empty.

import os
import re

from libqtile.log_utils import logger

from .style import ForgePoll, span

LOG = "/var/log/emerge.log"
TAIL_BYTES = 32 * 1024

_START = re.compile(r"^\d+:\s+>>> emerge \((\d+) of (\d+)\) (\S+) to ")
_PN = re.compile(r"^[^/]+/(.+?)-\d[^-/]*(?:-r\d+)?$")


def package_name(atom):
    """'x11-wm/qtile-0.37.1-r1' -> 'qtile'."""
    m = _PN.match(atom)
    return m.group(1) if m else atom


def parse_log_tail(lines):
    """State of the newest emerge run in the given log lines.

    Returns None when the newest run has terminated (or nothing is known),
    (0, 0, "") when a run started but no package is building yet (resolving
    deps, syncing), or (n, total, name) for the newest package started.
    """
    for line in reversed(lines):
        line = line.rstrip()
        if line.endswith("*** terminating."):
            return None
        m = _START.match(line)
        if m:
            return int(m.group(1)), int(m.group(2)), package_name(m.group(3))
        if "Started emerge on" in line:
            return 0, 0, ""
    return None


def read_tail(path, nbytes=TAIL_BYTES):
    # Only the end of the (multi-MB) log is read; the first, partial line is dropped.
    with open(path, "rb") as f:
        size = f.seek(0, os.SEEK_END)
        f.seek(max(0, size - nbytes))
        data = f.read()
    lines = data.decode("utf-8", "replace").splitlines()
    return lines[1:] if size > nbytes else lines


def is_emerge_cmdline(argv):
    """argv from /proc/PID/cmdline, e.g. ['/usr/bin/python3.14', '/usr/lib/python-exec/python3.14/emerge', ...]."""
    if not argv:
        return False
    first = os.path.basename(argv[0])
    if first == "emerge":
        return True
    return first.startswith("python") and len(argv) > 1 and os.path.basename(argv[1]) == "emerge"


def emerge_running(proc="/proc"):
    for pid in os.listdir(proc):
        if not pid.isdigit():
            continue
        try:
            with open(f"{proc}/{pid}/cmdline", "rb") as f:
                argv = f.read().decode("utf-8", "replace").split("\0")
        except OSError:
            continue
        if is_emerge_cmdline([a for a in argv if a]):
            return True
    return False


class Emerge(ForgePoll):
    """Portage build progress; zero width when no emerge is running."""

    defaults = [
        ("log", LOG, "Path of emerge.log"),
        ("busy_interval", 2, "Poll interval while a build runs"),
        ("idle_interval", 10, "Poll interval when idle"),
        ("label_color", "#c9a227", "Colour of 'emerge n/m'"),
        ("suffix", "", "Markup appended while visible (e.g. a separator)"),
    ]

    def __init__(self, **config):
        ForgePoll.__init__(self, **config)
        self.add_defaults(Emerge.defaults)
        self.update_interval = self.idle_interval
        self._warned = False

    def read(self):
        self.update_interval = self.idle_interval
        try:
            state = parse_log_tail(read_tail(self.log))
        except PermissionError:
            if not self._warned:
                logger.warning("Emerge: cannot read %s (add the user to the portage group)", self.log)
                self._warned = True
            return ""
        except FileNotFoundError:
            return ""
        # A run killed hard leaves no "terminating" line, so also require a live process.
        if state is None or not emerge_running():
            return ""
        self.update_interval = self.busy_interval
        n, total, name = state
        if not total:
            return span("emerge", self.label_color) + self.suffix
        return (span(f"emerge {n}/{total}", self.label_color) + " "
                + span(name, self.value_color) + self.suffix)
