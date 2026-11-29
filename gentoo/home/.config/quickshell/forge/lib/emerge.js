.pragma library
// Portage progress from the tail of /var/log/emerge.log, ported from qtile's
// widgets/emerge.py. Pure.

var START = /^\d+:\s+>>> emerge \((\d+) of (\d+)\) (\S+) to /;
var PN = /^[^\/]+\/(.+?)-\d[^-\/]*(?:-r\d+)?$/;

// "x11-wm/qtile-0.37.1-r1" -> "qtile".
function packageName(atom) {
    var m = PN.exec(atom);
    return m ? m[1] : atom;
}

// "x11-wm/qtile-0.37.1-r1" -> "0.37.1-r1".
function packageVersion(atom) {
    var name = packageName(atom);
    var i = atom.indexOf(name + "-");
    return i >= 0 && name !== atom ? atom.slice(i + name.length + 1) : "";
}

// State of the newest emerge run in the log's last lines: null when it has
// terminated (or nothing is known), { n: 0, total: 0 } while it resolves, else
// { n, total, name, version, atom } for the newest package started.
function parseTail(text) {
    var lines = text.split("\n");
    for (var i = lines.length - 1; i >= 0; i--) {
        var line = lines[i].replace(/\s+$/, "");
        if (/\*\*\* terminating\.$/.test(line))
            return null;
        var m = START.exec(line);
        if (m)
            return { n: Number(m[1]), total: Number(m[2]), atom: m[3], name: packageName(m[3]), version: packageVersion(m[3]) };
        if (line.indexOf("Started emerge on") >= 0)
            return { n: 0, total: 0, atom: "", name: "", version: "" };
    }
    return null;
}
