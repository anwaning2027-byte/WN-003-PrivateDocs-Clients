import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { stripTypeScriptTypes } from 'node:module';
import { describe, it } from 'node:test';

const source = new URL('../apps/harmonyos/entry/src/main/ets/', import.meta.url);
const read = (name) => readFile(new URL(name + '.ets', source), 'utf8');
const asData = (ts) => 'data:text/javascript;base64,' + Buffer.from(
  stripTypeScriptTypes(ts, { mode: 'transform' }),
).toString('base64');
const domain = asData((await read('Domain')).replace("import { image } from '@kit.ImageKit';", ''));
const fromDomain = (ts) => ts.replace("'./Domain'", JSON.stringify(domain));
const { RectPx, Region, Size, Source, Plan, Effect, Tool } = await import(domain);
const geometry = asData(fromDomain(await read('MaskGeometry')));
const { edgeAnchor, hitMask, changeMask, maskHandles } = await import(geometry);
const { orientationValue } = await import(asData(fromDomain(await read('ImportOrientation'))));

describe('HarmonyOS import orientation normalization', () => {
  it('accepts explicit undefined zero and all documented orientations', () => {
    assert.equal(orientationValue('Unknown Value 0'), 1);
    assert.equal(orientationValue(' 0 '), 1);
    for (let i = 1; i <= 8; i++) assert.equal(orientationValue(String(i)), i);
    assert.equal(orientationValue('Right-top'), 6);
    assert.equal(orientationValue('Right-bottom'), 7);
  });

  it('rejects invalid and ambiguous values', () => {
    for (const value of ['', '9', 'Unknown Value', 'Unknown Value 9', '01', '-1']) {
      assert.throws(() => orientationValue(value), { status: 19 });
    }
  });
});

describe('HarmonyOS mask geometry', () => {
  const r = new RectPx(50, 40, 150, 120);
  const regions = [new Region(r, new Effect()), new Region(new RectPx(70, 60, 90, 80), new Effect())];
  const size = new Size(200, 160);

  it('hits all eight handles, the topmost body, and the viewport margin', () => {
    for (const edge of maskHandles) {
      const x = edgeAnchor(r, edge, true), y = edgeAnchor(r, edge, false);
      const hit = hitMask(regions, 0, x, y, 1.5);
      assert.equal(hit?.edge, edge);
      assert.equal(hit?.index, 0);
    }
    assert.equal(hitMask(regions, 0, 45, 40, 2)?.edge, 'nw');
    assert.equal(hitMask(regions, -1, 80, 70, 2)?.index, 1);
    assert.equal(hitMask(regions, 0, 10, 10, 2), undefined);
  });

  it('maps displacement through fit times zoom once and clamps every edited edge', () => {
    assert.deepEqual(changeMask(r, size, 'move', 24, -9, 1.5), new RectPx(66, 34, 166, 114));
    assert.deepEqual(changeMask(r, size, 'move', 1000, -900, 1), new RectPx(100, 0, 200, 80));
    assert.deepEqual(changeMask(r, size, 'nw', 1000, -1000, 1), new RectPx(149, 0, 150, 120));
    assert.deepEqual(changeMask(r, size, 'se', 1000, -1000, 1), new RectPx(50, 40, 200, 41));
  });
});

// Exercise the editor methods directly without evaluating ArkUI rendering or a device event source.
const editor = await read('Editor');
const body = editor.slice(editor.indexOf('export struct EditorScreen'), editor.indexOf('  private add():'));
assert.ok(body.startsWith('export struct EditorScreen') && body.includes('private touch('));
const projected = asData(
  'import { Size, RectPx, Tool } from ' + JSON.stringify(domain) + ';\n' +
  'import { changeMask, hitMask } from ' + JSON.stringify(geometry) + ';\n' +
  'import { Palette } from ' + JSON.stringify(asData(await read('Design'))) + ';\n' +
  'enum TouchType { Down, Up, Move, Cancel }\n' +
  body.replace('struct EditorScreen', 'class EditorScreen').replace(/@(?:ObjectLink|Prop|State) /g, '') +
  '}',
);
const { EditorScreen } = await import(projected);

function editorFixture() {
  const screen = new EditorScreen(), plan = new Plan(), edits = [];
  plan.regions = [new Region(new RectPx(50, 40, 150, 120), new Effect())];
  screen.store = {
    plan, source: new Source('synthetic','input',new Size(200, 160),new Size(200, 160),false),
    foreground: true, busy: false, originalVisible: false, tool: Tool.Mask,
    edit: (plan) => edits.push(plan),
  };
  screen.canvasWidth = 200;
  return { screen, edits };
}

const p = (id,x,y) => ({ id, x, y });
const event = (screen,type,touches,changedTouches=touches) => screen.touch({ type,touches,changedTouches });

describe('HarmonyOS editor touch dispatch on host', () => {
  it('commits one ProcessingPlan after lifting a finger, including when zoomed', () => {
    const { screen, edits } = editorFixture();
    screen.zoom = 2;
    event(screen, 0, [p(1, 100, 155)]);
    event(screen, 2, [p(1, 120, 165)]);
    assert.equal(edits.length, 0);
    event(screen, 1, [], [p(1, 122, 165)]);
    assert.deepEqual(edits.map(plan => plan.regions[0].rect), [new RectPx(61,45,161,125)]);
    assert.equal(screen.canvasOwnsTouch, false);
  });

  it('abandons a draft after cancellation or a second finger, then accepts a new drag', () => {
    const { screen, edits } = editorFixture();
    event(screen, 0, [p(1, 100, 155)]);
    event(screen, 2, [p(1, 120, 165)]);
    event(screen, 3, []);
    assert.equal(edits.length, 0);
    event(screen, 0, [p(2, 100, 155)]);
    event(screen, 2, [p(2, 110, 165)]);
    event(screen, 0, [p(2, 110, 165),p(3, 140, 165)],[p(3,140,165)]);
    assert.equal(screen.ghost, undefined);
    event(screen, 2, [p(2, 100, 165),p(3, 150, 165)]);
    assert.ok(screen.zoom>1);
    event(screen, 1, [p(2, 100, 165)],[p(3,150,165)]);
    event(screen, 2, [p(2, 120, 175)]);
    event(screen, 1, [],[p(2,120,175)]);
    assert.equal(edits.length, 0);
    assert.equal(screen.canvasOwnsTouch, false);
    event(screen, 0, [p(4, 125, 165)]);
    event(screen, 1, [],[p(4,140,170)]);
    assert.equal(edits.length, 1);
  });
});
