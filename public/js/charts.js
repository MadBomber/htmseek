// Vega and Vega-Lite charts in HTMseek's colours.
//
//   const chart = await draw(el, spec, { click: (datum, view) => …, signals: { name: value => … } });
//   chart.view   the Vega view;  chart.stop()  call it in unmount
//
// spec is Vega-Lite unless its $schema says Vega. Give data inline
// ({ data: { values } }); width "container" fills el.

import { token, translucent, THEME_CHANGE } from './tokens.js';

let loaded;
function load() {
  const script = file => new Promise((done, fail) => {
    const tag = Object.assign(document.createElement('script'), { src: `/vendor/${file}`, onload: done, onerror: () => fail(new Error(`${file} did not load.`)) });
    document.head.append(tag);
  });
  return loaded ??= script('vega.js').then(() => script('vega-lite.js'))
    .then(() => Promise.all([import('/vendor/vega-interpreter.js?v=1'), script('vega-embed.js')])).then(([{ expressionInterpreter }]) => expressionInterpreter);
}

// Colours in a specification are names, never values: "var(--c1)", as ui.js
// has them, or "token:c1", as the server writes them (crew/vega.rb). With an
// alpha, for the stops of a gradient: "token:document/0.6". draw()
// puts in what the theme has, so that a saved picture has real colours, and
// draws again when the theme changes.
const NAMED = /^(?:token:([a-z0-9-]+)(?:\/(0?\.\d+|[01]))?|var\(--([a-z0-9-]+)\))$/;

/** A copy of a specification with every named colour read. */
export function resolved(value, read = token) {
  if (typeof value === 'string' || value instanceof String) {
    const name = NAMED.exec(value);
    if (!name) return String(value);
    const [, told, alpha, variable] = name;
    return alpha ? translucent(read(told), Number(alpha)) : read(told ?? variable);
  }
  if (Array.isArray(value)) return value.map(one => resolved(one, read));
  if (value?.constructor !== Object) return value;
  return Object.fromEntries(Object.entries(value).map(([key, one]) => [key, resolved(one, read)]));
}

// karyogram.js (step 2.5) mixes two steps of the ramp by their hex digits, so
// slice() of one gives a digit of the value. Goes when it uses color-mix().
const step = name => Object.assign(new String(`var(--${name})`), { slice: (...at) => token(name).slice(...at) });

export const COLORS = [1, 2, 3, 4, 5, 6, 7, 8].map(place => `var(--c${place})`);
export const RAMP = [1, 2, 3, 4, 5, 6, 7].map(at => step(`ramp-${at}`)); // little to much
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

/** A Vega view that is made again when the theme changes, with the signals and
 *  the rows it had. make() gives what vegaEmbed gives. */
export async function painted(make, on = globalThis) {
  let result = await make(), stopped = false, turn = 0;
  const listened = [];
  const adopt = view => {
    const add = view.addSignalListener.bind(view);
    view.addSignalListener = (name, handler) => { listened.push([name, handler]); return add(name, handler); };
  };
  adopt(result.view);
  const repaint = async () => {
    const mine = ++turn, state = result.view.getState(), handlers = listened.splice(0);
    result.finalize();
    const made = await make();
    if (stopped || mine !== turn) { made.finalize(); return; }
    result = made;
    adopt(result.view);
    result.view.setState(state);
    for (const [name, handler] of handlers) result.view.addSignalListener(name, handler);
  };
  on.addEventListener(THEME_CHANGE, repaint);
  return {
    get view() { return result.view; },
    stop() { stopped = true; on.removeEventListener(THEME_CHANGE, repaint); result.finalize(); }
  };
}

export async function draw(el, spec, { click, signals = {}, actions = false } = {}) {
  const interpreter = await load();
  el.classList.add('chart');
  const vega = /\/vega\//.test(spec.$schema || '');
  const chart = await painted(async () => {
    const made = await vegaEmbed(el, resolved(spec), {
      mode: vega ? 'vega' : 'vega-lite', renderer: 'svg', actions, config: resolved(THEME), theme: undefined,
      ast: true, expr: interpreter, // no eval: see POLICY in app.rb
      tooltip: { theme: 'htmseek' }
    });
    if (click) made.view.addEventListener('click', (_event, item) => { if (item?.datum) click(item.datum, made.view, item); });
    return made;
  });
  for (const [name, handler] of Object.entries(signals)) chart.view.addSignalListener(name, (_name, value) => handler(value));
  // Vega measures a "container" width again only when the window changes, not when the drawer opens
  let width = el.clientWidth;
  const watcher = new ResizeObserver(() => {
    if (el.clientWidth === width || !el.clientWidth) return;
    width = el.clientWidth;
    dispatchEvent(new Event('resize'));
  });
  watcher.observe(el);
  return { get view() { return chart.view; }, stop() { watcher.disconnect(); chart.stop(); } };
}
