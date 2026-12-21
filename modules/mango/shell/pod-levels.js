.pragma library

// When the centre pod's brightness OSD shows (tests/pod-levels-test.js).
// Brightness.qml only says when the value changes, and stops polling while
// the pod is hidden, so:
//   - the first reading is only remembered;
//   - `baseline` (the pod shown again, or a new max_brightness) takes the
//     current value as the last one, and for SETTLE ms after it a change is
//     only remembered: that is the first poll catching up with a change made
//     while hidden, not a key press;
//   - a value outside 0..1 (brightness read before max_brightness) never
//     shows.
// state: {last: -1 (nothing read) or 0..1, quiet: ms until changes show}

var SETTLE = 600;

function initial() {
    return { last: -1, quiet: 0 };
}

function baseline(value, now) {
    return { last: value, quiet: now + SETTLE };
}

// A reading: {show, state}.
function read(state, value, now) {
    var show = state.last >= 0 && now >= state.quiet && value >= 0 && value <= 1
        && Math.abs(value - state.last) > 0.001;
    return { show: show, state: { last: value, quiet: state.quiet } };
}
