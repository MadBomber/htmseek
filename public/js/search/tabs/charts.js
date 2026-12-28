// Distributions: how the documents of the search spread over the years, the
// facets and the terms, and what they name and when. Every mark narrows. The
// numbers are of api/charts; charts of plugins are those of the slot "observatory".
import { manifest } from '../../api.js';
import { add, viewsOf } from '../../components/extensions.js';
import { Figure, carried, restore } from '../../observatory/figure.js';
import { gridChart } from '../../observatory/grid.js';
import { valuesChart } from '../../observatory/values.js';
import { yearsChart } from '../../observatory/years.js';
import { h } from '../../ui.js';

const DOCUMENTS = manifest.wording?.documents || 'documents';

/** The charts of an answer, each with what it is drawn from */
export function chartsOf({ years, groups, grid, total }, query, documents = DOCUMENTS) {
  if (!total) return [];
  return [
    { wide: true, chart: yearsChart(documents), data: { years, chosen: query.years } },
    grid && { wide: true, chart: gridChart(documents), data: { grid, total } },
    ...groups.map(group => ({ chart: valuesChart(group, documents), data: { values: group.values, more: group.more, widens: group.widens, total } }))
  ].filter(Boolean);
}

let tab = null;

export function mount(element, { signal, state }) {
  const status = h('p.said', { role: 'status' }), panels = h('div.panels'), others = h('div.panels.of-plugins');
  element.append(status, panels, others);
  const context = () => ({ query: state.now().query, narrow: state.narrow, go: query => state.go({ query }) });
  const mine = tab = { element, signal, state, status, panels, others, context, figures: [], key: null, turn: 0, total: null, given: {} };
  mine.extensions = viewsOf('observatory').map(view => {
    const place = h('div');
    others.append(place);
    return add(view, place, null, { query: state.now().query });
  });
  let wait = 0, wide = 0;
  mine.watcher = new ResizeObserver(([entry]) => {
    const now = Math.round(entry.contentRect.width);
    if (Math.abs(now - wide) < 3) return;
    wide = now;
    clearTimeout(wait);
    wait = setTimeout(() => mine.figures.forEach(figure => figure.refit()), 120);
  });
  mine.watcher.observe(element);
  mine.stop = () => { clearTimeout(wait); mine.watcher.disconnect(); mine.figures.forEach(figure => figure.leave()); mine.extensions.forEach(one => one.leave()); };
  style();
}

export function update({ query, answer }) {
  const mine = tab;
  if (!mine) return;
  mine.extensions.forEach(one => one.update(null, { query, answer }));
  // Another search, or the same one after the collection has changed
  if (query.fingerprint() === mine.key && !(answer && mine.total != null && answer.total !== mine.total)) return;
  load(mine, query);
}

export function unmount() {
  tab?.stop();
  tab = null;
}

export async function load(mine, query) {
  const turn = ++mine.turn, late = () => turn !== mine.turn || tab !== mine || mine.signal.aborted;
  mine.key = query.fingerprint();
  mine.total = null;
  // What is there is of another search: it fades until this one is counted, and cannot be chosen.
  // A click there would undo the one before. The focus is noted before it is taken away
  if (!mine.waiting) mine.kept = carried(mine.figures);
  hold(mine, true);
  mine.status.textContent = 'Counting…';
  try {
    const answer = await mine.state.ask('/api/charts', query, { signal: mine.signal });
    if (late()) return;
    mine.total = answer.total;
    mine.others.hidden = !answer.total; // of nothing a plugin has nothing to say either
    await draw(mine, answer, query);
  } catch (error) {
    if (late()) return;
    if (error.name === 'AbortError') { mine.key = null; return; }
    mine.key = null;
    settled(mine);
    mine.figures.forEach(figure => figure.leave());
    mine.figures = [];
    mine.panels.replaceChildren(h('div.empty.wide', { role: 'alert' }, h('p', error.message), h('button.btn', { type: 'button', onclick: () => load(mine, mine.state.now().query) }, 'Try again')));
  }
}

export function hold(mine, on) {
  mine.waiting = on;
  mine.panels.inert = mine.others.inert = on;
  for (const [name, value] of [['data-waiting', ''], ['aria-busy', 'true']]) {
    if (on) mine.element.setAttribute(name, value); else mine.element.removeAttribute(name);
  }
  if (!on) mine.others.dispatchEvent?.(new Event('released'));
}

function settled(mine) {
  hold(mine, false);
  mine.status.textContent = '';
}

async function draw(mine, answer, query) {
  const made = chartsOf(answer, query).map(({ chart, data, wide }) => {
    const figure = new Figure(chart, mine.context);
    if (wide) figure.root.classList.add('wide');
    return { figure, data };
  });
  const before = mine.figures;
  mine.panels.style.minHeight = `${mine.panels.offsetHeight}px`; // so that the page does not jump
  before.forEach(figure => figure.leave());
  mine.figures = made.map(one => one.figure);
  mine.panels.replaceChildren(...(made.length ? mine.figures.map(figure => figure.root)
    : [h('div.empty.wide', h('h2', 'Nothing to draw'), h('p', answer.total ? 'These have nothing to count by.' : 'Nothing matches all of that. Take something away above, or use other words.'))]));
  settled(mine);
  made.forEach(({ figure, data }) => figure.fill(data));
  if (mine.kept) restore(mine.figures, mine.kept);
  for (const { figure } of made) {
    await figure.draw().catch(error => {
      console.error(error);
      figure.el.replaceChildren(h('div.empty', { role: 'alert' }, h('p', error.message)));
    });
  }
  mine.panels.style.minHeight = '';
}

function style() {
  if (document.getElementById('style-charts')) return;
  document.head.append(Object.assign(document.createElement('link'), { id: 'style-charts', rel: 'stylesheet', href: '/css/charts.css' }));
}
