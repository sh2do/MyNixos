#!/usr/bin/env python3
"""Print the focused window title for waybar's custom/window module.

mango 0.19.0 streams one JSON object per line from `mmsg watch focusing-client`.
"""
import json
import subprocess
import sys

proc = subprocess.Popen(["mmsg", "watch", "focusing-client"],
                        stdout=subprocess.PIPE, text=True)
last = None
for line in proc.stdout:
    try:
        title = json.loads(line).get("title") or ""
    except (ValueError, AttributeError):
        continue
    title = title.replace("\n", " ")
    if title != last:
        print(title, flush=True)
        last = title
sys.exit(proc.wait())
