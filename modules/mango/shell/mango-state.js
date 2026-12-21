.pragma library

// Pure helpers over mango's `mmsg watch` JSON (see Mango.qml). No flatMap or
// other newer methods: Qt's JS engine lacks some of them.

// One line of mmsg output as an object; null for bad JSON or {"error":…}.
function parse(line) {
    var o;
    try {
        o = JSON.parse(line);
    } catch (e) {
        return null;
    }
    if (o === null || typeof o !== "object" || o.error !== undefined)
        return null;
    return o;
}

// The tags of one monitor that are active or hold clients, in order, as
// {index, active, occupied, urgent, layout}. `allTags` is the `all_tags` array.
function tagsFor(allTags, monitor) {
    var r = [];
    var list = allTags || [];
    for (var i = 0; i < list.length; i++) {
        if (list[i].monitor !== monitor)
            continue;
        var tags = list[i].tags || [];
        for (var j = 0; j < tags.length; j++) {
            var t = tags[j];
            var occupied = (t.client_count || 0) > 0;
            if (t.is_active || occupied)
                r.push({ index: t.index, active: !!t.is_active, occupied: occupied, urgent: !!t.is_urgent, layout: t.layout });
        }
    }
    r.sort(function (a, b) { return a.index - b.index; });
    return r;
}

function glyph(symbol) {
    if (symbol === "T") return "▥";
    if (symbol === "DW") return "◩";
    if (symbol === "G") return "▦";
    return "·";
}

// Layout symbol of the first active tag on that monitor, or "".
function activeLayout(allTags, monitor) {
    var list = allTags || [];
    for (var i = 0; i < list.length; i++) {
        if (list[i].monitor !== monitor)
            continue;
        var tags = list[i].tags || [];
        for (var j = 0; j < tags.length; j++)
            if (tags[j].is_active)
                return tags[j].layout;
    }
    return "";
}

// True while the focused client is fullscreen, showing, and on that monitor
// (focusing-client is global, so another monitor's game must not count).
function fullscreen(client, monitor) {
    return !!(client && typeof client === "object" && client.monitor === monitor && client.is_focused && client.is_fullscreen
        && client.is_visible && !client.is_minimized);
}
