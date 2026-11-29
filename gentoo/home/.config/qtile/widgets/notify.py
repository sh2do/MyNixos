# The bar's notification line. qtile's widget.Notify is the session's
# notification server (org.freedesktop.Notifications over dbus_fast); this
# subclass only changes how a notification is drawn: summary in the text
# colour, a shortened body dimmed after it, critical ones in the urgent colour
# (and they stay until clicked). No background blocks.
#   click = dismiss · scroll = older/newer · right click = default action

import re

from libqtile.command.base import expose_command
from libqtile.notify import notifier
from libqtile.widget import Notify

from .style import span


def shorten(text, limit):
    """One line, at most `limit` characters (an ellipsis marks the cut)."""
    text = " ".join(str(text or "").split())
    if limit and len(text) > limit:
        return text[: max(0, limit - 1)].rstrip() + "…"
    return text


def notify_text(summary, body, urgency, colors, max_summary=48, max_body=72):
    """Markup for one notification. colors: dict with bell, summary, body, urgent, low."""
    # Bodies may carry simple markup (<b>, <a href>); show the text only.
    body = re.sub(r"<[^>]*>", "", str(body or ""))
    summary, body = shorten(summary, max_summary), shorten(body, max_body)
    if urgency == 2:
        bell, head = colors["urgent"], colors["urgent"]
    elif urgency == 0:
        bell, head = colors["low"], colors["low"]
    else:
        bell, head = colors["bell"], colors["summary"]
    text = span("\uf0f3", bell)
    text += " " + span(summary, head)
    if body:
        text += "  " + span(body, colors["body"])
    return text


class ForgeNotify(Notify):
    defaults = [
        ("bell_color", "#f2a0c4", "Colour of the bell glyph for normal notifications"),
        ("body_color", "#a89c8c", "Colour of the body text"),
        ("max_summary", 48, "Longest summary shown"),
        ("max_body", 72, "Longest body shown"),
    ]

    def __init__(self, **config):
        Notify.__init__(self, **config)
        self.add_defaults(ForgeNotify.defaults)

    def set_notif_text(self, notif):
        urgency = getattr(notif.hints.get("urgency"), "value", 1)
        colors = {"bell": self.bell_color, "summary": self.foreground, "body": self.body_color,
                  "urgent": self.foreground_urgent, "low": self.foreground_low}
        self.text = notify_text(notif.summary, notif.body, urgency, colors,
                                self.max_summary, self.max_body)
        self.background = self.background_normal

    @expose_command()
    def clear(self, *args, **kwargs):
        """Dismiss the notification shown."""
        # Notify.clear indexes the history; clicking an empty bar would raise.
        if notifier is None or not notifier.notifications:
            self.text = ""
            self.bar.draw()
            return
        Notify.clear(self, *args, **kwargs)

    @expose_command()
    def display(self):
        """Show the notification at the current history position."""
        if notifier is None or not notifier.notifications:
            return
        Notify.display(self)

