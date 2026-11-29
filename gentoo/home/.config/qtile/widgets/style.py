# Shared markup helpers and the base widget for the Forge bar.

import html
import re

from libqtile.log_utils import logger
from libqtile.widget import base


def span(text, color):
    return f'<span foreground="{color}">{html.escape(str(text), quote=False)}</span>'


def parse_wpctl(out):
    """'Volume: 0.45 [MUTED]' -> (45, True); None if it is not wpctl output."""
    m = re.search(r"Volume:\s*([\d.]+)(\s*\[MUTED\])?", out or "")
    if not m:
        return None
    return round(float(m.group(1)) * 100), bool(m.group(2))


def volume_parser(label_color, value_color):
    # parse= callback for GenPollCommand; anything unexpected shows nothing.
    def parse(out):
        try:
            vol = parse_wpctl(out)
        except Exception:
            return ""
        if vol is None:
            return ""
        pct, muted = vol
        return span("vol", label_color) + " " + span("muted" if muted else f"{pct}%", value_color)
    return parse


def clock_format(label_color):
    # The date is the "label", the time the value (inherits the widget foreground).
    return span("%a %d %b", label_color) + "  %H:%M"


class ForgePoll(base.BackgroundPoll):
    """BackgroundPoll that never kills its timer: read() errors show nothing.

    BackgroundPoll stops rescheduling if poll() raises or returns None, so this
    always returns a string. Subclasses implement read() and may change
    self.update_interval from it to poll faster or slower.
    """

    defaults = [
        ("label_color", "#a89c8c", "Colour of the lowercase labels"),
        ("value_color", "#e8dccb", "Colour of the values"),
    ]

    def __init__(self, **config):
        base.BackgroundPoll.__init__(self, "", **config)
        self.add_defaults(ForgePoll.defaults)
        self._failed = False

    def read(self):
        return ""

    def poll(self):
        try:
            text = self.read()
            self._failed = False
            return text or ""
        except Exception:
            if not self._failed:
                logger.exception("%s: read failed, showing nothing", self.name)
            self._failed = True
            return ""
