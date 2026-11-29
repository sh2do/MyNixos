# Whether the NVIDIA dGPU is awake, from PCI runtime PM. Reading
# power/runtime_status never wakes the card; nvidia-smi does, so it only runs
# while the card is already active, and at most every smi_interval seconds so
# its own queries can't keep the card from suspending again.

import glob
import subprocess
import time

from .style import ForgePoll, span

NVIDIA = "0x10de"


def _read(path):
    with open(path) as f:
        return f.read().strip()


def find_nvidia_gpu(root="/sys/bus/pci/devices"):
    """sysfs dir of the first NVIDIA display controller (class 0x03xxxx)."""
    for d in sorted(glob.glob(f"{root}/*")):
        try:
            if _read(f"{d}/vendor") == NVIDIA and _read(f"{d}/class").startswith("0x03"):
                return d
        except OSError:
            continue
    return None


def parse_runtime_status(text):
    """'active' -> 'on', 'suspended'/'suspending' -> 'off', 'resuming' -> 'waking', else None."""
    return {"active": "on", "suspended": "off", "suspending": "off", "resuming": "waking"}.get(text.strip())


def parse_smi(text):
    """'37, 48' (utilization.gpu, temperature.gpu, csv,noheader,nounits) -> (37, 48)."""
    util, temp = (int(x.strip()) for x in text.strip().splitlines()[0].split(","))
    return util, temp


class Gpu(ForgePoll):
    defaults = [
        ("update_interval", 5, "Poll interval"),
        ("on_color", "#7a8fa6", "Colour of 'gpu on'"),
        ("smi", True, "Add nvidia-smi load and temperature while the card is awake"),
        ("smi_interval", 30, "Minimum seconds between nvidia-smi runs"),
        ("smi_timeout", 3, "nvidia-smi timeout in seconds"),
    ]

    def __init__(self, **config):
        ForgePoll.__init__(self, **config)
        self.add_defaults(Gpu.defaults)
        self._dev = None
        self._smi = None
        self._smi_at = 0.0

    def _query_smi(self):
        if time.monotonic() - self._smi_at < self.smi_interval:
            return self._smi
        self._smi_at = time.monotonic()
        try:
            out = subprocess.run(
                ["nvidia-smi", "--query-gpu=utilization.gpu,temperature.gpu",
                 "--format=csv,noheader,nounits"],
                capture_output=True, text=True, timeout=self.smi_timeout, check=True).stdout
            self._smi = parse_smi(out)
        except Exception:
            self._smi = None
        return self._smi

    def read(self):
        if self._dev is None:
            self._dev = find_nvidia_gpu()
            if self._dev is None:
                return ""
        try:
            state = parse_runtime_status(_read(f"{self._dev}/power/runtime_status"))
        except OSError:
            self._dev = None
            return ""
        if state is None:
            return ""
        if state == "off":
            self._smi, self._smi_at = None, 0.0
            return span("gpu off", self.label_color)
        text = span("gpu on", self.on_color)
        if state == "on" and self.smi:
            smi = self._query_smi()
            if smi:
                text += " " + span(f"{smi[0]}% {smi[1]}°", self.value_color)
        return text
