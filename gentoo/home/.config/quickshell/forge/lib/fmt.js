.pragma library
// Small formatting helpers shared by the bar and the cards. Pure.

// 0..1 of the way through a track; 0 when the length is unknown.
function progress(position, length) {
    if (!(length > 0) || !(position > 0))
        return 0;
    return Math.min(1, position / length);
}

// Seconds -> "3:07" or "1:02:09".
function duration(s) {
    if (!(s >= 0) || !isFinite(s))
        return "0:00";
    s = Math.floor(s);
    var h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = s % 60;
    var ss = (sec < 10 ? "0" : "") + sec;
    if (h > 0)
        return h + ":" + (m < 10 ? "0" : "") + m + ":" + ss;
    return m + ":" + ss;
}

// "title · artist", either alone when the other is missing.
function nowPlaying(title, artist) {
    if (title && artist)
        return title + " · " + artist;
    return title || artist || "";
}

// Bytes -> "12.3G" style, base 1024.
function bytes(n) {
    var units = ["B", "K", "M", "G", "T"];
    var i = 0;
    while (n >= 1024 && i < units.length - 1) {
        n /= 1024;
        i++;
    }
    return (n >= 100 || i === 0 ? Math.round(n) : n.toFixed(1)) + units[i];
}

// Used of total, the unit once: "5.2 / 30.7G" (each side in the total's unit).
function pair(used, total) {
    var units = ["B", "K", "M", "G", "T"];
    var i = 0, t = total;
    while (t >= 1024 && i < units.length - 1) {
        t /= 1024;
        i++;
    }
    var u = used / Math.pow(1024, i);
    function f(n) {
        return n >= 100 || i === 0 ? String(Math.round(n)) : n.toFixed(1);
    }
    return f(u) + " / " + f(t) + units[i];
}

// The month grid: 6 weeks x 7 days starting Monday, each
// { day, inMonth, today } for the month of (year, month0).
function monthGrid(year, month0, now) {
    var first = new Date(year, month0, 1);
    var offset = (first.getDay() + 6) % 7; // Monday = 0
    var start = new Date(year, month0, 1 - offset);
    var cells = [];
    for (var i = 0; i < 42; i++) {
        var d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i);
        cells.push({
            day: d.getDate(),
            inMonth: d.getMonth() === month0,
            today: d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth() && d.getDate() === now.getDate()
        });
    }
    // Drop a trailing week that lies wholly in the next month.
    if (!cells[35].inMonth)
        cells = cells.slice(0, 35);
    return cells;
}
