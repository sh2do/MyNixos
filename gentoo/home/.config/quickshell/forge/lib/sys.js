.pragma library
// Parsing for the system card, ported from qtile's widgets/heat.py and gpu.py
// (written and tested for this machine). Pure.

// /proc/stat -> { idle, total } jiffies of the first "cpu " line
// (idle + iowait; guest time is already counted in user).
function procStat(text) {
    var lines = text.split("\n");
    for (var i = 0; i < lines.length; i++) {
        if (lines[i].indexOf("cpu ") === 0) {
            var f = lines[i].trim().split(/\s+/).slice(1, 9).map(Number);
            var total = 0;
            for (var j = 0; j < f.length; j++)
                total += f[j];
            return { idle: f[3] + f[4], total: total };
        }
    }
    return null;
}

// Percent busy between two procStat() readings, or -1 when unknown.
function cpuPercent(prev, cur) {
    if (!prev || !cur)
        return -1;
    var didle = cur.idle - prev.idle, dtotal = cur.total - prev.total;
    if (dtotal <= 0)
        return 0;
    return Math.round(100 * (dtotal - didle) / dtotal);
}

// /proc/meminfo -> { total, used } bytes (used = total - available).
function memInfo(text) {
    var total = -1, avail = -1;
    var m = /MemTotal:\s+(\d+)/.exec(text);
    if (m)
        total = Number(m[1]) * 1024;
    m = /MemAvailable:\s+(\d+)/.exec(text);
    if (m)
        avail = Number(m[1]) * 1024;
    if (total <= 0 || avail < 0)
        return null;
    return { total: total, used: total - avail };
}

// `df -B1 --output=size,used /home` -> { total, used } bytes.
function df(text) {
    var lines = text.trim().split("\n");
    if (lines.length < 2)
        return null;
    var f = lines[lines.length - 1].trim().split(/\s+/).map(Number);
    if (f.length < 2 || !(f[0] > 0))
        return null;
    return { total: f[0], used: f[1] };
}

// A hwmon/thermal millidegree reading -> whole degrees, or -1.
function millidegrees(text) {
    var v = parseInt(String(text).trim(), 10);
    return isNaN(v) ? -1 : Math.round(v / 1000);
}

// PCI runtime PM state -> "on" | "off" | "waking" | "" (unknown).
function runtimeStatus(text) {
    var map = { active: "on", suspended: "off", suspending: "off", resuming: "waking" };
    return map[String(text).trim()] || "";
}
