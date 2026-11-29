# Standalone checks of the widgets' parsing functions (not imported by config.py).
# Run from the qtile config dir:  python3 -m widgets.test_widgets

import os
import tempfile

from widgets.emerge import is_emerge_cmdline, package_name, parse_log_tail, read_tail
from widgets.gpu import find_nvidia_gpu, parse_runtime_status, parse_smi
from widgets.heat import cpu_percent, find_temp_input, heat_color, parse_millidegrees, parse_proc_stat
from widgets.notify import notify_text, shorten
from widgets.packages import count_installed, count_updates, format_age, packages_text, parse_timestamp
from widgets.style import parse_wpctl, volume_parser

FINISHED = """\
1795941122:  ::: completed emerge (2 of 2) gui-apps/awww-0.12.1-r2 to /
1795941122:  *** Finished. Cleaning up...
1795941122:  *** exiting successfully.
1795941122:  *** terminating.""".splitlines()

RUNNING = FINISHED + """\
1795941567: Started emerge on: Nov 29, 2026 11:39:27
1795941567:  *** emerge --update --deep @world
1795941567:  >>> emerge (13 of 78) dev-libs/glib-2.84.1 to /
1795941600:  ::: completed emerge (13 of 78) dev-libs/glib-2.84.1 to /
1795941601:  >>> emerge (14 of 78) x11-terms/kitty-0.44.0-r1 to /
1795941601:  === (14 of 78) Compiling/Merging (x11-terms/kitty-0.44.0-r1::/var/db/repos/gentoo/x11-terms/kitty/kitty-0.44.0-r1.ebuild)""".splitlines()

RESOLVING = FINISHED + """\
1795941567: Started emerge on: Nov 29, 2026 11:39:27
1795941567:  *** emerge --update --deep @world""".splitlines()

# Ctrl+C: emerge still logs "terminating" without "exiting successfully".
INTERRUPTED = RUNNING + """\
1795941700:  *** exiting unsuccessfully with status '130'.
1795941700:  *** terminating.""".splitlines()

STAT_A = "cpu  100 0 50 800 50 0 0 0 0 0\ncpu0 1 2 3 4 5 6 7 8 0 0\nintr 1\n"
STAT_B = "cpu  160 0 70 900 70 0 0 0 0 0\ncpu0 1 2 3 4 5 6 7 8 0 0\nintr 2\n"


def test_emerge():
    assert parse_log_tail(FINISHED) is None
    assert parse_log_tail(RUNNING) == (14, 78, "kitty")
    assert parse_log_tail(RESOLVING) == (0, 0, "")
    assert parse_log_tail(INTERRUPTED) is None
    assert parse_log_tail([]) is None
    assert package_name("x11-wm/qtile-0.37.1-r1") == "qtile"
    assert package_name("dev-qt/qt6-base-6.9.1") == "qt6-base"
    assert package_name("gui-libs/gtk-layer-shell-0.9.2_p20250101") == "gtk-layer-shell"
    assert package_name("app-misc/foo-9999") == "foo"
    assert is_emerge_cmdline(["/usr/bin/python3.14", "/usr/lib/python-exec/python3.14/emerge", "-uDN", "@world"])
    assert is_emerge_cmdline(["emerge", "-av", "kitty"])
    assert not is_emerge_cmdline(["/usr/bin/python3.14", "/usr/bin/qtile", "start"])
    assert not is_emerge_cmdline(["nvim", "emerge.log"])
    assert not is_emerge_cmdline([])
    # Tail read: only the end of a big file, first partial line dropped.
    with tempfile.NamedTemporaryFile("w", delete=False) as f:
        f.write("x" * 100000 + "\n" + "\n".join(RUNNING) + "\n")
    try:
        lines = read_tail(f.name, nbytes=4096)
        assert not lines[0].startswith("x") and parse_log_tail(lines) == (14, 78, "kitty")
    finally:
        os.unlink(f.name)


def test_heat():
    a, b = parse_proc_stat(STAT_A), parse_proc_stat(STAT_B)
    assert a == (850, 1000) and b == (970, 1200)
    assert cpu_percent(a, b) == 40  # 200 jiffies, 120 idle
    assert cpu_percent(a, a) == 0
    assert parse_millidegrees("54000\n") == 54
    assert heat_color(54, 80, 95, "n", "h", "c") == "n"
    assert heat_color(80, 80, 95, "n", "h", "c") == "h"
    assert heat_color(97, 80, 95, "n", "h", "c") == "c"
    assert heat_color(None, 80, 95, "n", "h", "c") == "n"
    # Fake sysfs: coretemp package sensor wins over the thermal zone.
    with tempfile.TemporaryDirectory() as root:
        hw, th = f"{root}/hwmon", f"{root}/thermal"
        files = {f"{hw}/hwmon0/name": "nvme", f"{hw}/hwmon6/name": "coretemp",
                 f"{hw}/hwmon6/temp1_label": "Package id 0", f"{hw}/hwmon6/temp1_input": "43000",
                 f"{hw}/hwmon6/temp2_label": "Core 0",
                 f"{th}/thermal_zone4/type": "x86_pkg_temp", f"{th}/thermal_zone4/temp": "44000"}
        for path, text in files.items():
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w") as f:
                f.write(text + "\n")
        assert find_temp_input(hw, th) == f"{hw}/hwmon6/temp1_input"
        os.unlink(f"{hw}/hwmon6/name")
        assert find_temp_input(hw, th) == f"{th}/thermal_zone4/temp"


def test_gpu():
    assert parse_runtime_status("active\n") == "on"
    assert parse_runtime_status("suspended\n") == "off"
    assert parse_runtime_status("suspending") == "off"
    assert parse_runtime_status("resuming") == "waking"
    assert parse_runtime_status("unsupported") is None
    assert parse_runtime_status("error") is None
    assert parse_smi("37, 48\n") == (37, 48)
    with tempfile.TemporaryDirectory() as root:
        for addr, vendor, cls in (("0000:00:02.0", "0x8086", "0x030000"),
                                  ("0000:01:00.0", "0x10de", "0x030000"),
                                  ("0000:01:00.1", "0x10de", "0x040300")):
            os.makedirs(f"{root}/{addr}")
            for name, text in (("vendor", vendor), ("class", cls)):
                with open(f"{root}/{addr}/{name}", "w") as f:
                    f.write(text + "\n")
        assert find_nvidia_gpu(root) == f"{root}/0000:01:00.0"


def test_volume():
    assert parse_wpctl("Volume: 0.45\n") == (45, False)
    assert parse_wpctl("Volume: 0.30 [MUTED]\n") == (30, True)
    assert parse_wpctl("sh: wpctl: not found") is None
    parse = volume_parser("#dim", "#fg")
    assert parse("Volume: 1.00") == '<span foreground="#dim">vol</span> <span foreground="#fg">100%</span>'
    assert "muted" in parse("Volume: 0.30 [MUTED]")
    assert parse("garbage") == ""


EMERGE_P = """\

These are the packages that would be merged, in order:

Calculating dependencies  ... done!
[ebuild     U  ] dev-libs/glib-2.84.2 [2.84.1]
[ebuild  N     ] dev-libs/libfoo-1.0
[ebuild  NS    ] dev-lang/python-3.15.0 [3.14.1]
[ebuild   R    ] x11-terms/kitty-0.44.0-r1
[ebuild     UD ] media-libs/bar-1.2 [1.3]
[binary     U  ] app-misc/baz-2.0 [1.0]
[blocks b      ] app-misc/old ("app-misc/old" is soft blocking app-misc/new-1.0)
"""


def test_packages():
    assert count_updates(EMERGE_P) == 5
    assert count_updates("") == 0
    assert count_updates("[ebuild   R    ] x11-terms/kitty-0.44.0\n") == 0
    assert parse_timestamp("Sat, 28 Nov 2026 17:00:00 +0000\n") == 1795885200
    assert format_age(59) == "0m"
    assert format_age(45 * 60) == "45m"
    assert format_age(5 * 3600 + 10) == "5h"
    assert format_age(47 * 3600) == "47h"
    assert format_age(2 * 86400 + 5) == "2d"
    assert format_age(-5) == "0m"
    text = packages_text(812, 5, 2 * 86400, "#l", "#v", "#h", "#s")
    assert text == ('<span foreground="#l">pkgs</span> <span foreground="#v">812</span>'
                    ' <span foreground="#l">·</span> <span foreground="#h">5↑</span>'
                    ' <span foreground="#l">·</span> <span foreground="#v">2d</span>')
    # No updates (or unknown) hides the arrow; a stale tree changes the age colour.
    assert "↑" not in packages_text(812, 0, 3600, "#l", "#v", "#h", "#s")
    assert "↑" not in packages_text(812, None, None, "#l", "#v", "#h", "#s")
    assert '<span foreground="#s">8d</span>' in packages_text(812, None, 8 * 86400, "#l", "#v", "#h", "#s")
    with tempfile.TemporaryDirectory() as root:
        for d in ("app-misc/foo-1.0", "app-misc/bar-2", "dev-libs/baz-3", "dev-libs/-MERGING-qux-1"):
            os.makedirs(f"{root}/{d}")
        open(f"{root}/app-misc/stray-file", "w").close()
        assert count_installed(root) == 3


def test_notify():
    assert shorten("  a\n b  c ", 0) == "a b c"
    assert shorten("abcdefghij", 5) == "abcd…"
    assert shorten(None, 5) == ""
    colors = {"bell": "#b", "summary": "#s", "body": "#d", "urgent": "#u", "low": "#l"}
    text = notify_text("Build done", "<b>kitty</b> & friends", 1, colors)
    assert text == ('<span foreground="#b">\uf0f3</span> <span foreground="#s">Build done</span>'
                    '  <span foreground="#d">kitty &amp; friends</span>')
    assert notify_text("Battery low", "", 2, colors).count('foreground="#u"') == 2
    assert '<span foreground="#l">hi</span>' in notify_text("hi", "", 0, colors)


if __name__ == "__main__":
    for name, fn in list(globals().items()):
        if name.startswith("test_"):
            fn()
            print("ok", name)
