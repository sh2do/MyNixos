// Tests for modules/mango/shell/pod-levels.js (run: nix run nixpkgs#nodejs -- tests/pod-levels-test.js).
// The library is a QML `.pragma library` file; strip that line and run it in a vm context.
const assert = require("assert");
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const src = fs.readFileSync(path.join(__dirname, "../modules/mango/shell/pod-levels.js"), "utf8")
  .replace(/^\.pragma library.*$/m, "");
const L = {};
vm.createContext(L);
vm.runInContext(src, L);

// Feed readings in order; each is [atMs, value]. Returns the shows.
function feed(state, steps) {
  const shows = [];
  for (const [t, v] of steps) {
    const r = L.read(state, v, t);
    state = r.state;
    shows.push(r.show);
  }
  return { state, shows };
}

const tests = {
  the_first_reading_is_only_remembered() {
    const r = feed(L.initial(), [[0, 0.5]]);
    assert.deepStrictEqual(r.shows, [false]);
    assert.strictEqual(r.state.last, 0.5);
  },
  a_change_after_that_shows() {
    assert.deepStrictEqual(feed(L.initial(), [[0, 0.5], [100, 0.55]]).shows, [false, true]);
  },
  a_tiny_drift_does_not_show() {
    assert.deepStrictEqual(feed(L.initial(), [[0, 0.5], [100, 0.5005]]).shows, [false, false]);
  },
  // Shown again (a fullscreen window closed): the current value is the
  // baseline, so the next key press shows at once...
  rebaseline_keeps_the_next_press() {
    const s = L.baseline(0.4, 1000);
    assert.deepStrictEqual(feed(s, [[2000, 0.45]]).shows, [true]);
  },
  // ...but the catch-up poll (a change made while hidden) is only remembered.
  rebaseline_swallows_the_catch_up_poll() {
    const s = L.baseline(0.4, 1000);
    const r = feed(s, [[1000 + L.SETTLE - 1, 0.7], [1000 + L.SETTLE + 100, 0.75]]);
    assert.deepStrictEqual(r.shows, [false, true]);
  },
  // brightness read before max_brightness: a raw count, never shown.
  out_of_range_is_never_shown() {
    const r = feed(L.initial(), [[0, 0.5], [100, 412]]);
    assert.deepStrictEqual(r.shows, [false, false]);
  },
  a_new_max_rebaselines_without_showing() {
    assert.deepStrictEqual(feed(L.initial(), [[0, 412]]).shows, [false]);
    const s = L.baseline(0.4, 50);
    assert.deepStrictEqual(feed(s, [[50 + L.SETTLE + 1, 0.45]]).shows, [true]);
  },
};

let failed = 0;
for (const [name, fn] of Object.entries(tests)) {
  try {
    fn();
    console.log("PASS " + name);
  } catch (e) {
    failed++;
    console.log("FAIL " + name + ": " + e.message);
  }
}
console.log(`${Object.keys(tests).length - failed}/${Object.keys(tests).length} passed`);
process.exit(failed ? 1 : 0);
