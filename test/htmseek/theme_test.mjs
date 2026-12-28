// The colours of the theme in the browser, and how it is changed. Run by
// theme_test.rb, or alone: node --test test/htmseek/theme_test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';

const values = { '--c1': ' #338ced ', '--ink': '#e9eef6' };
let reads = 0;
globalThis.document = { documentElement: {}, getElementById: () => null, querySelector: () => null };
globalThis.getComputedStyle = () => ({ getPropertyValue: name => { reads++; return values[name] ?? ''; } });
const heard = new EventTarget();
globalThis.addEventListener = heard.addEventListener.bind(heard);
const { token, faded, forget, THEME_CHANGE } = await import('../../public/js/tokens.js');

test('a token is read from the root element once', () => {
  forget();
  reads = 0;
  assert.deepEqual([token('c1'), token('c1')], ['#338ced', '#338ced']);
  assert.equal(reads, 1);
  assert.equal(faded('ink', 0.5), '#e9eef680');
  assert.equal(token('nothing'), '');
});

test('it is read again after the theme changed', () => {
  forget();
  assert.equal(token('c1'), '#338ced');
  values['--c1'] = '#1b6cc8';
  assert.equal(token('c1'), '#338ced');
  heard.dispatchEvent(new Event(THEME_CHANGE));
  assert.equal(token('c1'), '#1b6cc8');
});

/** theme.js run on a page of its own */
function page(choice, { light = false, theme = 'dark' } = {}) {
  const system = Object.assign(new EventTarget(), { matches: light });
  const document = Object.assign(new EventTarget(), { documentElement: { dataset: { theme, themeChoice: choice } }, cookie: '' });
  const told = [];
  runInNewContext(readFileSync(new URL('../../public/js/theme.js', import.meta.url), 'utf8'),
    { document, matchMedia: () => system, dispatchEvent: event => told.push(event.type), Event, encodeURIComponent });
  const choose = value => {
    const event = new Event('change');
    Object.defineProperty(event, 'target', { value: { value, matches: () => true } });
    document.dispatchEvent(event);
  };
  const follow = matches => { system.matches = matches; system.dispatchEvent(new Event('change')); };
  return { data: document.documentElement.dataset, document, told, choose, follow };
}

test('"system" is painted as the system has it, and follows it', () => {
  const made = page('system', { light: true });
  assert.equal(made.data.theme, 'light');
  made.follow(false);
  assert.equal(made.data.theme, 'dark');
  assert.deepEqual(made.told, ['themechange', 'themechange']);
});

test('a chosen theme does not follow the system', () => {
  const made = page('dark');
  made.follow(true);
  assert.equal(made.data.theme, 'dark');
  assert.deepEqual(made.told, []);
});

test('a choice is painted, told and kept in the cookie', () => {
  const made = page('dark');
  made.choose('moss');
  assert.equal(made.data.theme, 'moss');
  assert.equal(made.data.themeChoice, 'moss');
  assert.match(made.document.cookie, /^theme=moss; path=\/; max-age=\d+; samesite=lax$/);
  assert.deepEqual(made.told, ['themechange']);
});

// ── what step 2.7 made of the colours of the page ──
const { entityColours, KINDS } = await import('../../public/js/ui.js');
const { resolved, painted, RAMP } = await import('../../public/js/charts.js');
const { look } = await import('../../public/js/graph/renderer.js');

test('an entity type has the colour of its place, whatever its name', () => {
  const made = entityColours([{ type: 'soil', place: 3 }, { type: 'mulch' }, { type: 'plant', place: 1 }]);
  assert.deepEqual(Object.entries(made), [['plant', 'var(--c1)'], ['soil', 'var(--c3)']]);
  assert.deepEqual(entityColours(), {});
  assert.equal(KINDS.article.color, 'var(--document)');
});

test('a specification gets the values of the colours it names', () => {
  const read = name => `<${name}>`, when = new Date(0);
  const spec = { color: 'token:c1', range: ['var(--ink)', RAMP[1], 'steelblue'], when, title: 'var(--x) is no name here' };
  assert.deepEqual(resolved(spec, read), { color: '<c1>', range: ['<ink>', '<ramp-2>', 'steelblue'], when, title: 'var(--x) is no name here' });
  assert.equal(spec.color, 'token:c1');
  assert.equal(resolved('token:document/0.5', () => '#000000'), '#00000080');
});

test('a step of the ramp can still be taken apart into its digits', () => {
  forget();
  values['--ramp-1'] = '#12233d';
  assert.equal(String(RAMP[0]), 'var(--ramp-1)');
  assert.equal(RAMP[0].slice(1, 3), '12');
});

/** A Vega view, as far as painted() knows one */
function fakeChart(state) {
  const listeners = [];
  const view = { listeners, addSignalListener: (name, handler) => listeners.push([name, handler]), getState: () => state, setState(given) { this.had = given; } };
  return { view, finalized: false, finalize() { this.finalized = true; } };
}
const turn = () => new Promise(done => setImmediate(done));

test('a chart is made again in the new theme, with what it had', async () => {
  const on = new EventTarget(), made = [];
  const chart = await painted(async () => { made.push(fakeChart({ signals: { brush: made.length } })); return made.at(-1); }, on);
  const handler = () => {};
  chart.view.addSignalListener('brush', handler);
  on.dispatchEvent(new Event(THEME_CHANGE));
  await turn();
  assert.equal(made.length, 2);
  assert.ok(made[0].finalized);
  assert.equal(chart.view, made[1].view);
  assert.deepEqual(chart.view.had, { signals: { brush: 0 } });
  assert.deepEqual(chart.view.listeners, [['brush', handler]]);
  chart.stop();
  assert.ok(made[1].finalized);
  on.dispatchEvent(new Event(THEME_CHANGE));
  await turn();
  assert.equal(made.length, 2);
});

test('the graph adds light on a dark field and lays colour on a light one', () => {
  const theme = values => name => values[name];
  const dark = look(theme({ field: '#070b13', ink: '#e9eef6' })), light = look(theme({ field: '#f3f6fa', ink: '#000000' }));
  assert.deepEqual([dark.light, dark.bright], [false, [1, 1, 1]]);
  assert.deepEqual([light.light, light.bright], [true, [0, 0, 0]]);
});
