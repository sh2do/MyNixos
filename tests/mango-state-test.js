// Tests for modules/mango/shell/mango-state.js (run: nix run nixpkgs#nodejs -- tests/mango-state-test.js).
// The library is a QML `.pragma library` file; strip that line and run it in a vm context.
const assert = require("assert");
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const src = fs.readFileSync(path.join(__dirname, "../modules/mango/shell/mango-state.js"), "utf8")
  .replace(/^\.pragma library.*$/m, "");
const S = {};
vm.createContext(S);
vm.runInContext(src, S);

const tag = (index, over) => Object.assign({ index, is_active: false, is_urgent: false, layout: "T", client_count: 0 }, over);
const mon = (monitor, tags) => ({ monitor, tags });
const ids = r => Array.from(r.map(t => t.index));
const client = over => Object.assign({ id: 1, appid: "foot", title: "foot", monitor: "HEADLESS-1", tags: [1],
  is_visible: true, is_focused: true, is_fullscreen: true, is_minimized: false }, over);

const tests = {
  keeps_only_the_monitor() {
    const all = [mon("A", [tag(1, { is_active: true })]), mon("B", [tag(2, { is_active: true })])];
    assert.deepStrictEqual(ids(S.tagsFor(all, "B")), [2]);
  },
  hides_empty_inactive_tags() {
    const all = [mon("A", [tag(1), tag(2, { is_active: true }), tag(3, { client_count: 2 })])];
    assert.deepStrictEqual(ids(S.tagsFor(all, "A")), [2, 3]);
  },
  sorts_by_index() {
    const all = [mon("A", [tag(3, { client_count: 1 }), tag(1, { is_active: true }), tag(2, { client_count: 1 })])];
    assert.deepStrictEqual(ids(S.tagsFor(all, "A")), [1, 2, 3]);
  },
  tag_fields() {
    const all = [mon("A", [tag(2, { is_active: true, is_urgent: true, client_count: 1, layout: "DW" })])];
    assert.deepStrictEqual(JSON.parse(JSON.stringify(S.tagsFor(all, "A"))),
      [{ index: 2, active: true, occupied: true, urgent: true, layout: "DW" }]);
  },
  unknown_monitor_is_empty() {
    assert.strictEqual(S.tagsFor([mon("A", [tag(1, { is_active: true })])], "Z").length, 0);
    assert.strictEqual(S.tagsFor(null, "A").length, 0);
  },
  glyphs() {
    assert.strictEqual(S.glyph("T"), "▥");
    assert.strictEqual(S.glyph("DW"), "◩");
    assert.strictEqual(S.glyph("G"), "▦");
    assert.strictEqual(S.glyph("zzz"), "·");
  },
  active_layout_of_monitor() {
    const all = [mon("A", [tag(1, { layout: "T" }), tag(2, { is_active: true, layout: "DW" })]),
                 mon("B", [tag(1, { is_active: true, layout: "G" })])];
    assert.strictEqual(S.activeLayout(all, "A"), "DW");
    assert.strictEqual(S.activeLayout(all, "B"), "G");
    assert.strictEqual(S.activeLayout(all, "Z"), "");
  },
  fullscreen_only_when_focused_and_visible() {
    assert.strictEqual(S.fullscreen(client({ is_focused: false }), "HEADLESS-1"), false);
    assert.strictEqual(S.fullscreen(client({ is_visible: false }), "HEADLESS-1"), false);
    assert.strictEqual(S.fullscreen(client({ is_minimized: true }), "HEADLESS-1"), false);
    assert.strictEqual(S.fullscreen(client(), "HEADLESS-1"), true);
  },
  fullscreen_only_on_its_monitor() {
    const c = client({ monitor: "HDMI-A-1" });
    assert.strictEqual(S.fullscreen(c, "eDP-1"), false);
    assert.strictEqual(S.fullscreen(c, "HDMI-A-1"), true);
  },
  ignores_error_lines() {
    assert.strictEqual(S.parse('{"error":"no focused client"}'), null);
    assert.strictEqual(S.parse("garbage"), null);
    assert.strictEqual(S.parse('{"id":1}').id, 1);
  },
  fullscreen_of_null_is_false() {
    assert.strictEqual(S.fullscreen(null, "HEADLESS-1"), false);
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
