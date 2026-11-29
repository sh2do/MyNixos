# Portage at a glance: "pkgs 839 · 5↑ · 2d" = installed packages, updates
# waiting for @world, and how long ago the tree was synced. The update count
# comes from `emerge -puDN @world` (as the user, who is in the portage group),
# run in its own thread: hourly, on click, and soon after a sync or a merge
# (rate-limited). Nothing here blocks qtile's event loop.

import email.utils
import os
import subprocess
import threading
import time

from libqtile.log_utils import logger

from .emerge import emerge_running
from .style import ForgePoll, span

VDB = "/var/db/pkg"
TIMESTAMP = "/var/db/repos/gentoo/metadata/timestamp.chk"
CHECK_CMD = ["nice", "-n", "15", "emerge", "-puDN", "--quiet", "--color=n", "@world"]


def count_installed(vdb=VDB):
    """Installed packages = /var/db/pkg/<category>/<package-version> dirs.

    In-progress merges ("-MERGING-foo-1.0") are not counted.
    """
    n = 0
    for cat in os.scandir(vdb):
        if not cat.is_dir() or cat.name.startswith("."):
            continue
        n += sum(1 for p in os.scandir(cat.path) if p.is_dir() and not p.name.startswith(("-", ".")))
    return n


def parse_timestamp(text):
    """'Sat, 28 Nov 2026 17:00:00 +0000' -> epoch seconds."""
    return email.utils.parsedate_to_datetime(text.strip()).timestamp()


def format_age(seconds):
    """Short age: '12m', '5h', '2d'."""
    seconds = max(0, int(seconds))
    if seconds < 3600:
        return f"{seconds // 60}m"
    if seconds < 48 * 3600:
        return f"{seconds // 3600}h"
    return f"{seconds // 86400}d"


def count_updates(output):
    """Count '[ebuild  N    ]' / '[ebuild     U  ]' lines in emerge -p output.

    New (N, also NS) and upgrades/downgrades (U, D) count, from source or a
    binary package; rebuilds (R) and blockers don't.
    """
    n = 0
    for line in output.splitlines():
        line = line.strip()
        if not line.startswith(("[ebuild", "[binary")):
            continue
        flags = line[7: line.find("]")]
        if any(f in flags for f in ("N", "U", "D")):
            n += 1
    return n


def packages_text(installed, updates, age, label, value, hot, stale_color, stale_after=7 * 86400):
    """Markup for the bar. updates None = not known yet (or the check failed): hidden."""
    parts = [span("pkgs", label) + " " + span(installed, value)]
    if updates:
        parts.append(span(f"{updates}↑", hot))
    if age is not None:
        parts.append(span(format_age(age), stale_color if age >= stale_after else value))
    return (" " + span("·", label) + " ").join(parts)


class Packages(ForgePoll):
    """Installed count, updates waiting and sync age. Click: re-check and open the library."""

    defaults = [
        ("update_interval", 60, "How often the cheap parts (count, sync age) are re-read"),
        ("check_every", 3600, "Seconds between background update checks"),
        ("check_min_gap", 300, "Least seconds between checks triggered by a sync or merge"),
        ("hot_color", "#f2a0c4", "Colour of the update count"),
        ("stale_color", "#c3a3f0", "Colour of the sync age once it is a week old"),
        ("on_click", "forge-library packages", "Command run on left click"),
        ("vdb", VDB, "Portage's installed-package database"),
        ("timestamp", TIMESTAMP, "The tree's metadata/timestamp.chk"),
    ]

    def __init__(self, **config):
        ForgePoll.__init__(self, **config)
        self.add_defaults(Packages.defaults)
        self.updates = None
        self._checking = False
        self._last_check = 0.0
        self._seen = None  # (vdb mtime, timestamp mtime) at the last check
        self._lock = threading.Lock()
        self._finalized = False
        self.add_callbacks({"Button1": self.click})

    def finalize(self):
        # A check may still be running after a config reload; it must not touch us.
        self._finalized = True
        ForgePoll.finalize(self)

    def _mtimes(self):
        out = []
        for path in (self.vdb, self.timestamp):
            try:
                out.append(os.stat(path).st_mtime)
            except OSError:
                out.append(None)
        return tuple(out)

    def _due(self, now):
        if self._last_check == 0:
            return True
        if now - self._last_check >= self.check_every:
            return True
        # A sync or a merge changed things: re-check, but not too often.
        return self._mtimes() != self._seen and now - self._last_check >= self.check_min_gap

    def check_now(self):
        """Start a background `emerge -p` unless one is running already."""
        with self._lock:
            if self._checking:
                return
            self._checking = True
        threading.Thread(target=self._check, name="forge-packages", daemon=True).start()

    def _check(self):
        try:
            seen = self._mtimes()
            # Don't add a second emerge while a real one is building.
            if emerge_running():
                return
            res = subprocess.run(CHECK_CMD, capture_output=True, text=True, timeout=600,
                                 stdin=subprocess.DEVNULL)
            n = count_updates(res.stdout)
            if res.returncode != 0 and n == 0:
                logger.warning("Packages: emerge -p exited %s: %s", res.returncode, res.stderr.strip()[-300:])
                self.updates = None
            else:
                self.updates = n
            self._seen = seen
        except Exception:
            logger.exception("Packages: update check failed")
            self.updates = None
        finally:
            self._last_check = time.time()
            with self._lock:
                self._checking = False
            if not self._finalized:
                try:
                    self.qtile.call_soon_threadsafe(self.force_update)
                except Exception:
                    pass

    def click(self):
        self.check_now()
        self.qtile.spawn(self.on_click)

    def read(self):
        now = time.time()
        if self._due(now):
            self.check_now()
        installed = count_installed(self.vdb)
        try:
            with open(self.timestamp) as f:
                age = now - parse_timestamp(f.read())
        except (OSError, ValueError, TypeError):
            age = None
        return packages_text(installed, self.updates, age, self.label_color, self.value_color,
                             self.hot_color, self.stale_color)
