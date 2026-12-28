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
const { resolved, painted, leaving, RAMP } = await import('../../public/js/charts.js');
const { look, laysOver } = await import('../../public/js/graph/renderer.js');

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
function fakeChart(rows) {
  const listeners = [];
  const view = { rows, listeners, addSignalListener: (name, handler) => listeners.push([name, handler]), getState() { return this.rows; }, setState(given) { this.rows = given; } };
  return { view, finalized: false, finalize() { this.finalized = true; } };
}
const turn = () => new Promise(done => setImmediate(done));

/** painted() over views that are there when finish() is called */
function slowChart(options = {}) {
  const on = new EventTarget(), made = [], waiting = [];
  const make = () => new Promise(done => waiting.push(() => { made.push(fakeChart(made.length)); done(made.at(-1)); }));
  const change = () => on.dispatchEvent(new Event(THEME_CHANGE));
  const finish = async () => { waiting.shift()(); await turn(); };
  return { on, made, waiting, change, finish, chart: painted(make, { on, ...options }) };
}

test('a chart is made again in the new theme, with what it had', async () => {
  const slow = slowChart();
  await slow.finish();
  const chart = await slow.chart, handler = () => {};
  chart.view.addSignalListener('brush', handler);
  slow.change();
  chart.view.rows = 'lit while the new one is made';
  await slow.finish();
  assert.ok(slow.made[0].finalized);
  assert.equal(chart.view, slow.made[1].view);
  assert.equal(chart.view.rows, 'lit while the new one is made');
  assert.deepEqual(chart.view.listeners, [['brush', handler]]);
  chart.stop();
  assert.ok(slow.made[1].finalized);
  slow.change();
  assert.equal(slow.waiting.length, 0);
});

test('two changes in a row lose no listener, and end in the last theme', async () => {
  const slow = slowChart();
  await slow.finish();
  const chart = await slow.chart, handler = () => {};
  chart.view.addSignalListener('brush', handler);
  slow.change();
  slow.change();
  slow.change();
  assert.equal(slow.waiting.length, 1, 'one view at a time');
  await slow.finish();
  await slow.finish();
  assert.equal(slow.waiting.length, 0);
  assert.equal(chart.view, slow.made[2].view);
  assert.deepEqual(chart.view.listeners, [['brush', handler]]);
});

test('a change during the first drawing draws once more', async () => {
  const slow = slowChart();
  slow.change();
  await slow.finish();
  await slow.finish();
  const chart = await slow.chart;
  assert.equal(chart.view, slow.made[1].view);
});

test('a chart whose element has left the page stops by itself', async () => {
  const el = { isConnected: false }, gone = leaving(el);
  assert.equal(gone(), false, 'not there yet is not gone');
  el.isConnected = true;
  const slow = slowChart({ gone });
  await slow.finish();
  await slow.chart;
  el.isConnected = false;
  slow.change();
  assert.ok(slow.made[0].finalized);
  assert.equal(slow.waiting.length, 0);
});

test('only a card of 8 bits on a light field lays instead of summing', () => {
  assert.deepEqual([[true, true], [true, false], [false, false], [false, true]].map(([deep, light]) => laysOver(deep, light)), [false, false, false, true]);
});

test('the graph adds light on a dark field and lays colour on a light one', () => {
  const theme = values => name => values[name];
  const dark = look(theme({ field: '#070b13', ink: '#e9eef6' })), light = look(theme({ field: '#f3f6fa', ink: '#000000' }));
  assert.deepEqual([dark.light, dark.bright], [false, [1, 1, 1]]);
  assert.deepEqual([light.light, light.bright], [true, [0, 0, 0]]);
});
