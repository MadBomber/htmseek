// Vega and Vega-Lite charts in HTMseek's colours.
//
//   const chart = await draw(el, spec, { click: (datum, view) => …, on: { mouseup: datum => … }, signals: { name: value => … } });
//   chart.view   the Vega view;  chart.stop()  call it in unmount
//
// spec is Vega-Lite unless its $schema says Vega. Give data inline
// ({ data: { values } }); width "container" fills el.

import { token, translucent, THEME_CHANGE } from './tokens.js';
import { fingered, follow, unfollow } from './tips/following.js';

// Vega, Vega-Lite and Vega-Embed are one module and the interpreter of Vega's expressions another. Their names are in the
// page's import map (config/importmap.rb), their files in vendor/javascript, made by vendor/npm/build.rb. They are
// fetched when the first chart is drawn.
let loaded;
function load() {
  return loaded ??= Promise.all([import('vega-embed'), import('vega-interpreter')])
    .then(([{ default: embed }, { expressionInterpreter }]) => ({ embed, interpreter: expressionInterpreter }));
}

// Colours in a specification are names, never values: "var(--c1)", as ui.js
// has them, or "token:c1", as the server writes them (crew/vega.rb). With an
// alpha, for the stops of a gradient: "token:document/0.6". draw()
// puts in what the theme has, so that a saved picture has real colours, and
// draws again when the theme changes.
const NAMED = /^(?:token:([a-z0-9-]+)(?:\/(0?\.\d+|[01]))?|var\(--([a-z0-9-]+)\))$/;

/** A copy of a specification with every named colour read. */
export function resolved(value, read = token) {
  if (typeof value === 'string') {
    const name = NAMED.exec(value);
    if (!name) return String(value);
    const [, told, alpha, variable] = name;
    return alpha ? translucent(read(told), Number(alpha)) : read(told ?? variable);
  }
  if (Array.isArray(value)) return value.map(one => resolved(one, read));
  if (value?.constructor !== Object) return value;
  return Object.fromEntries(Object.entries(value).map(([key, one]) => [key, resolved(one, read)]));
}

/** A specification without a tooltip handler of its own (usermeta.embedOptions), which would be heard before ours and
 *  come up under the pointer. */
export function heard(spec) {
  const { tooltip: _theirs, ...options } = spec.usermeta?.embedOptions ?? {};
  return spec.usermeta?.embedOptions ? { ...spec, usermeta: { ...spec.usermeta, embedOptions: options } } : spec;
}

export const COLORS = [1, 2, 3, 4, 5, 6, 7, 8].map(place => `var(--c${place})`);
export const RAMP = [1, 2, 3, 4, 5, 6, 7].map(step => `var(--ramp-${step})`); // little to much
const INK = 'var(--ink)', INK2 = 'var(--ink-2)', LINE = 'var(--line)', FONT = 'Archivo, system-ui, sans-serif';

export const THEME = {
  background: 'transparent', font: FONT, padding: 0,
  view: { stroke: 'transparent' },
  title: { color: INK, font: FONT, fontSize: 14, fontWeight: 600, anchor: 'start', subtitleColor: INK2, subtitleFont: FONT, subtitleFontSize: 12, offset: 12 },
  axis: { labelColor: INK2, titleColor: INK2, gridColor: LINE, domainColor: LINE, tickColor: LINE, labelFont: FONT, titleFont: FONT,
          labelFontSize: 12, titleFontSize: 12, titleFontWeight: 400, gridWidth: 1, tickSize: 4, labelPadding: 6 },
  axisBand: { grid: false, ticks: false, domain: false },
  legend: { labelColor: INK2, titleColor: INK2, labelFont: FONT, titleFont: FONT, labelFontSize: 12, titleFontSize: 12, titleFontWeight: 400, symbolSize: 90, symbolStrokeWidth: 0 },
  header: { labelColor: INK, titleColor: INK2, labelFont: FONT, titleFont: FONT, labelFontSize: 12 },
  text: { color: INK, font: FONT, fontSize: 12 },
  bar: { color: COLORS[0], cornerRadiusEnd: 3 }, line: { color: COLORS[0], strokeWidth: 2 }, area: { color: COLORS[0] },
  point: { color: COLORS[0], filled: true, size: 70 }, circle: { color: COLORS[0], size: 70 }, rule: { color: LINE },
  rect: { color: COLORS[0] }, arc: { stroke: 'var(--panel)', strokeWidth: 1 },
  range: { category: COLORS, ramp: RAMP, heatmap: RAMP, ordinal: RAMP }
};

/** A Vega view that is made again when the theme changes, with the signals, the
 *  rows and the listeners it had. make() gives what vegaEmbed gives. One that
 *  is gone() stops by itself. */
export async function painted(make, { on = globalThis, gone = () => false } = {}) {
  const listened = [];
  let result, stale = false, painting = false, stopped = false;

  // the listeners are kept for good: every view gets all of them
  const adopt = made => {
    const add = made.view.addSignalListener.bind(made.view);
    for (const [name, handler] of listened) add(name, handler);
    made.view.addSignalListener = (name, handler) => { listened.push([name, handler]); return add(name, handler); };
    result = made;
  };
  // The old view lives until the new one is there, so that what is told to it meanwhile is not lost
  const replace = made => {
    const old = result;
    if (old) made.view.setState(old.view.getState());
    old?.finalize();
    adopt(made);
  };
  const stop = () => {
    if (stopped) return;
    stopped = true;
    on.removeEventListener(THEME_CHANGE, repaint);
    result?.finalize();
  };
  // One at a time: a change while a view is being made makes one more after it
  const repaint = async () => {
    if (gone()) return stop();
    stale = true;
    if (painting) return undefined;
    painting = true;
    try {
      while (stale && !stopped) {
        stale = false;
        const made = await make();
        if (!stopped) replace(made);
        else { made.finalize(); result ??= made; }
      }
    } finally { painting = false; }
    return undefined;
  };

  on.addEventListener(THEME_CHANGE, repaint); // before the first view: the theme may change while it is made
  try { await repaint(); } catch (error) { stop(); throw error; }
  return { get view() { return result.view; }, stop };
}

/** Whether an element that was in the document has been taken out of it. */
export function leaving(el) {
  let seen = el.isConnected;
  return () => { seen ||= el.isConnected; return seen && !el.isConnected; };
}

const worded = one => one !== null && typeof one === 'object' ? JSON.stringify(one) : String(one);

/** What Vega says of the mark under the pointer, as the card of a tooltip (tips/card.js): the field that is called
 *  "title" heads it, and every other field is a line with its name.
 *  @param value  a text, a list, or { name: value }; nothing when the pointer has left the mark
 *  @returns a text, { title, lines }, or null */
export function said(value) {
  if (value == null || value === '') return null;
  if (Array.isArray(value)) return { lines: value.map(worded) };
  if (typeof value !== 'object') return String(value);
  const { title, ...rest } = value;
  return { title: title == null ? undefined : worded(title), lines: Object.entries(rest).map(([name, one]) => [name, worded(one)]) };
}

/** Vega's tooltip handler. A mark of a chart is no element with a place a tooltip could be tied to, so its tooltip
 *  follows the pointer, clear of it. What it says, the chart's table says to who has no mouse. Vega takes it away
 *  when a finger is lifted, so that nobody could read it: it stays then, until the next touch (tips/following.js).
 *  @param tip  { show(what), hide(), fingered(): whether it was a finger that pointed last } */
export function teller(tip = { show: follow, hide: unfollow, fingered }) {
  let last = null;
  const tell = (_handler, event, _item, value) => {
    const what = said(value), key = JSON.stringify(what);
    if (!what && tip.fingered?.()) return;
    if (event?.type === 'pointerdown') last = null; // the touch itself has taken away what was shown
    if (key === last) return;
    last = key;
    if (what) tip.show(what); else tip.hide();
  };
  return Object.assign(tell, { stop() { if (last !== null && last !== 'null') tip.hide(); last = null; } });
}

// on: { mousedown: datum => … } for other events of a mark than a click
export async function draw(el, spec, { click, on = {}, signals = {}, actions = false } = {}) {
  const { embed, interpreter } = await load();
  el.classList.add('chart');
  const vega = /\/vega\//.test(spec.$schema || ''), gone = leaving(el), tooltip = teller();
  const chart = await painted(async () => {
    const made = await embed(el, heard(resolved(spec)), {
      mode: vega ? 'vega' : 'vega-lite', renderer: 'svg', actions, config: resolved(THEME), theme: undefined,
      ast: true, expr: interpreter, // no eval: see POLICY in app.rb
      tooltip
    });
    // a tap moves nothing, and Vega shows a tooltip only for what moves
    made.view.addEventListener('pointerdown', (event, item) => { if (event.pointerType === 'touch' && item?.tooltip != null) tooltip(null, event, item, item.tooltip); });
    if (click) made.view.addEventListener('click', (_event, item) => { if (item?.datum) click(item.datum, made.view, item); });
    for (const [name, handler] of Object.entries(on)) made.view.addEventListener(name, (_event, item) => { if (item?.datum) handler(item.datum, made.view, item); });
    return made;
  }, { gone });
  for (const [name, handler] of Object.entries(signals)) chart.view.addSignalListener(name, (_name, value) => handler(value));
  // Vega measures a "container" width again only when the window changes, not when the drawer opens
  let width = el.clientWidth;
  // taking the element off the page changes its size too: then nobody has to call stop()
  const watcher = new ResizeObserver(() => {
    if (gone()) { watcher.disconnect(); tooltip.stop(); chart.stop(); return; }
    if (el.clientWidth === width || !el.clientWidth) return;
    width = el.clientWidth;
    dispatchEvent(new Event('resize'));
  });
  watcher.observe(el);
  return { get view() { return chart.view; }, stop() { watcher.disconnect(); tooltip.stop(); chart.stop(); } };
}
