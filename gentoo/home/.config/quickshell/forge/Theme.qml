pragma Singleton

// Colours, type and sizes for the whole shell. Colours come from
// ~/.cache/forge/colors.json (forge-wall runs matugen) and follow it live; any
// missing or malformed key falls back to the built-in forge palette.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: theme

    readonly property var fallback: ({
        surface: "#161514",
        surface_container: "#1c1b19",
        surface_container_high: "#262421",
        outline_variant: "#3b3834",
        on_surface: "#d9d3cb",
        on_surface_variant: "#9a948c",
        ember: "#e8742a",
        brass: "#c9a227",
        steel: "#7a8fa6"
    })

    property var colours: fallback

    function pick(key) {
        const v = colours[key];
        return (typeof v === "string" && /^#[0-9a-fA-F]{6}$/.test(v)) ? v : fallback[key];
    }

    // QML properties can't start with "on" (signal handler prefix), hence text / textMuted.
    readonly property color surface: pick("surface")
    readonly property color container: pick("surface_container")
    readonly property color containerHigh: pick("surface_container_high")
    readonly property color outline: pick("outline_variant")
    readonly property color text: pick("on_surface")
    readonly property color textMuted: pick("on_surface_variant")
    readonly property color ember: pick("ember")
    readonly property color brass: pick("brass")
    readonly property color steel: pick("steel")

    // Card and bar fill: surface_container at ~92%.
    readonly property color panel: Qt.rgba(container.r, container.g, container.b, 0.92)

    readonly property string font: "JetBrains Mono"
    readonly property string iconFont: "Symbols Nerd Font"
    readonly property int small: 11
    readonly property int body: 13

    readonly property int cardRadius: 12
    readonly property int barRadius: 10
    readonly property int gap: 12
    readonly property int pad: 14
    readonly property int anim: 180

    FileView {
        path: Quickshell.env("HOME") + "/.cache/forge/colors.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                theme.colours = JSON.parse(text());
            } catch (e) {
                theme.colours = theme.fallback;
            }
        }
        onLoadFailed: theme.colours = theme.fallback
    }
}
