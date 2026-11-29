.pragma library
// Open-Meteo for the weather card. Pure: the URL, an answer reduced to the
// little the card shows (that is also what ~/.cache/forge/weather.json keeps),
// and WMO codes to words and Nerd Font glyphs.

function url(lat, lon) {
    return "https://api.open-meteo.com/v1/forecast?latitude=" + lat + "&longitude=" + lon
        + "&current=temperature_2m,apparent_temperature,weather_code,is_day,relative_humidity_2m,wind_speed_10m"
        + "&hourly=temperature_2m,weather_code,precipitation_probability"
        + "&timezone=auto&forecast_days=2";
}

// Six-hour periods of the day, by starting hour.
var PERIODS = [
    { from: 0, name: "night" },
    { from: 6, name: "morning" },
    { from: 12, name: "afternoon" },
    { from: 18, name: "evening" }
];

// An Open-Meteo answer (parsed JSON) at `nowMs` -> the reading:
// { updated, temp, feels, code, isDay, humidity, wind,
//   periods: [{ name, temp, code, rain }] x3 }, or null if it isn't one.
function reduce(a, nowMs) {
    if (!a || !a.current || typeof a.current.temperature_2m !== "number")
        return null;
    var c = a.current;
    var out = {
        updated: Math.round(nowMs / 1000),
        temp: Math.round(c.temperature_2m),
        feels: Math.round(typeof c.apparent_temperature === "number" ? c.apparent_temperature : c.temperature_2m),
        code: c.weather_code | 0,
        isDay: c.is_day === 1,
        humidity: typeof c.relative_humidity_2m === "number" ? Math.round(c.relative_humidity_2m) : -1,
        wind: typeof c.wind_speed_10m === "number" ? Math.round(c.wind_speed_10m) : -1,
        periods: []
    };
    var h = a.hourly;
    if (!h || !h.time)
        return out;
    // Local times ("2026-11-29T14:00"): the current one tells which period we're in.
    var nowStr = String(c.time || "");
    var today = nowStr.slice(0, 10), hour = parseInt(nowStr.slice(11, 13), 10) || 0;
    var cur = Math.floor(hour / 6);
    // Bucket the hours by (day, period); keep the three after the current one.
    var buckets = {};
    var order = [];
    for (var i = 0; i < h.time.length; i++) {
        var t = h.time[i], day = t.slice(0, 10), hr = parseInt(t.slice(11, 13), 10);
        var p = Math.floor(hr / 6);
        if (day < today || (day === today && p <= cur))
            continue;
        var key = day + "/" + p;
        if (!buckets[key]) {
            buckets[key] = { name: PERIODS[p].name, temps: [], code: 0, rain: 0 };
            order.push(key);
        }
        var b = buckets[key];
        b.temps.push(h.temperature_2m[i]);
        // Higher WMO codes are, broadly, the worse weather; the worst hour speaks for the period.
        b.code = Math.max(b.code, h.weather_code[i] | 0);
        if (h.precipitation_probability)
            b.rain = Math.max(b.rain, h.precipitation_probability[i] | 0);
    }
    for (var k = 0; k < order.length && out.periods.length < 3; k++) {
        var bb = buckets[order[k]];
        if (bb.temps.length < 6)
            continue;
        // Daytime periods by their high, night by its low, evening by its mean.
        var v = bb.name === "night" ? Math.min.apply(null, bb.temps)
            : bb.name === "evening" ? bb.temps.reduce(function (s, x) { return s + x; }, 0) / bb.temps.length
            : Math.max.apply(null, bb.temps);
        out.periods.push({ name: bb.name, temp: Math.round(v), code: bb.code, rain: bb.rain });
    }
    return out;
}

// A cached reading's text -> the reading, or null.
function parseCache(text) {
    try {
        var w = JSON.parse(text);
        return w && typeof w.temp === "number" && typeof w.updated === "number" ? w : null;
    } catch (e) {
        return null;
    }
}

// WMO code -> words.
function describe(code) {
    if (code === 0) return "clear";
    if (code === 1) return "mostly clear";
    if (code === 2) return "partly cloudy";
    if (code === 3) return "overcast";
    if (code === 45 || code === 48) return "fog";
    if (code >= 51 && code <= 57) return "drizzle";
    if (code >= 61 && code <= 67) return code >= 65 ? "heavy rain" : "rain";
    if (code >= 71 && code <= 77) return "snow";
    if (code >= 80 && code <= 82) return code === 82 ? "downpours" : "showers";
    if (code === 85 || code === 86) return "snow showers";
    if (code >= 95) return "thunderstorm";
    return "—";
}

// WMO code -> a Material Design glyph (Symbols Nerd Font).
function glyph(code, isDay) {
    if (code <= 1) return isDay ? "\u{F0599}" : "\u{F0594}";            // sunny / night
    if (code === 2) return isDay ? "\u{F0595}" : "\u{F0F31}";           // partly cloudy
    if (code === 3) return "\u{F0590}";                                 // cloudy
    if (code === 45 || code === 48) return "\u{F0591}";                 // fog
    if (code >= 51 && code <= 57) return "\u{F0F33}";                   // partly rainy
    if (code >= 61 && code <= 67) return code >= 65 ? "\u{F0596}" : "\u{F0597}";
    if (code >= 71 && code <= 77) return "\u{F0598}";
    if (code >= 80 && code <= 82) return code === 82 ? "\u{F0596}" : "\u{F0597}";
    if (code === 85 || code === 86) return "\u{F0598}";
    if (code >= 95) return "\u{F067E}";                                 // lightning + rain
    return "\u{F0590}";
}

// "updated 14 min ago" style age of a reading, from epoch seconds.
function age(updated, nowMs) {
    var m = Math.max(0, Math.round((nowMs / 1000 - updated) / 60));
    if (m < 1) return "just now";
    if (m < 60) return m + " min ago";
    var h = Math.round(m / 60);
    if (h < 48) return h + " h ago";
    return Math.round(h / 24) + " d ago";
}
