// How documents spread over the years, as bars. The grey ones are the whole collection. A click
// or a drag over them gives a span of years; the two fields beside them do the same for the keyboard.
import { count, h, s } from '../ui.js';
import { span } from './trail.js';

const MOST = 60; // bars
const STEPS = [1, 2, 5, 10, 20, 25, 50, 100, 200, 500, 1000, 2000, 5000, 10000];

/** @param all, now  [[year, documents]], of the collection and of the search
 *  @returns [{ from, to, all, now }] without a gap: a year each, or several when there are many */
export function bins(all, now, most = MOST) {
  const years = [...all, ...now].map(([year]) => year);
  if (!years.length) return [];
  const first = Math.min(...years), last = Math.max(...years);
  const size = STEPS.find(step => Math.floor(last / step) - Math.floor(first / step) < most) ?? STEPS.at(-1);
  const start = Math.floor(first / size), made = Array.from({ length: Math.floor(last / size) - start + 1 }, (_, i) => ({ from: Math.max(1, (start + i) * size), to: (start + i + 1) * size - 1, all: 0, now: 0 }));
  for (const [year, number] of all) made[Math.floor(year / size) - start].all += number;
  for (const [year, number] of now) made[Math.floor(year / size) - start].now += number;
  return made;
}

/** The years from one bar to another, whichever was first */
export const between = (bars, one, other) => [bars[Math.min(one, other)].from, bars[Math.max(one, other)].to];

/** Whether a bar is in what is chosen. Nothing chosen: all of them are */
export const within = ({ from, to }, years) => !years || (years[0] ?? -Infinity) <= to && (years[1] ?? Infinity) >= from;

export const named = ({ from, to }) => from === to ? `${from}` : `${from} to ${to}`;

/** What the two fields say, in the right order; null is open */
export function typed(from, to) {
  const [first, last] = [from, to].map(value => value ? Number(value) : null);
  return first !== null && last !== null && first > last ? [last, first] : [first, last];
}

/** @param counts   { all, now, undated } of an answer
 *  @param years     what is chosen: [from, to] or null
 *  @param choose(from, to)   both null: all years again
 *  @param tall      for a page that has the room
 *  @param undated()   asks for those without a date; without it they are only counted */
export function yearsChart(counts, { years = null, choose, tall = false, what = 'documents', undated = null }) {
  const bars = bins(counts.all, counts.now);
  if (!bars.length) return null;
  const W = 600, H = tall ? 150 : 72, step = W / bars.length, most = Math.max(1, ...bars.map(bar => Math.max(bar.all, bar.now)));
  // A few beside many are still seen: the heights are those of the roots
  const height = number => number ? Math.max(3, Math.sqrt(number / most) * H) : 0;
  const rest = years ? span(years) : `${bars[0].from} to ${Math.min(bars.at(-1).to, last(counts))}`;
  const says = h('small', rest);
  let start = null, end = null;

  const columns = bars.map((bar, i) => s('g', { class: 'year', 'data-out': !within(bar, years) },
    s('rect', { class: 'reach', x: i * step, y: 0, width: step, height: H }),
    s('rect', { class: 'all', x: i * step + step * .1, y: H - height(bar.all), width: step * .8, height: height(bar.all) }),
    s('rect', { class: 'now', x: i * step + step * .1, y: H - height(bar.now), width: step * .8, height: height(bar.now) })));
  const chart = s('svg', { viewBox: `0 0 ${W} ${H}`, preserveAspectRatio: 'none', role: 'img', 'aria-label': `By year: ${bars.filter(bar => bar.now).map(bar => `${named(bar)}: ${bar.now}`).join(', ') || 'none'}` }, columns);

  const place = event => {
    const { left, width } = chart.getBoundingClientRect();
    return Math.min(bars.length - 1, Math.max(0, Math.floor((event.clientX - left) / width * bars.length)));
  };
  const mark = () => columns.forEach((column, i) => column.toggleAttribute('data-picked', start !== null && i >= Math.min(start, end) && i <= Math.max(start, end)));
  const tell = at => { says.textContent = start !== null && start !== end ? span(between(bars, start, end)) : `${named(bars[at])}: ${count(bars[at].now)}${bars[at].now === bars[at].all ? '' : ` of ${count(bars[at].all)}`} ${what}`; };
  const stop = () => { start = end = null; mark(); says.textContent = rest; };

  chart.addEventListener('pointerdown', event => { if (event.button) return; start = end = place(event); chart.setPointerCapture(event.pointerId); mark(); tell(end); });
  chart.addEventListener('pointermove', event => { if (start !== null) { end = place(event); mark(); } tell(place(event)); });
  chart.addEventListener('pointerleave', () => { if (start === null) says.textContent = rest; });
  chart.addEventListener('pointercancel', stop);
  chart.addEventListener('pointerup', () => {
    if (start === null) return;
    const [from, to] = between(bars, start, end), again = years?.[0] === from && years?.[1] === to;
    stop();
    choose(...(again ? [null, null] : [from, to]));
  });

  return h(`figure.by-year${tall ? '.tall' : ''}`, chart, h('figcaption', says), fields(years, choose),
    counts.undated > 0 && h('small.undated', undated ? h('button.btn.bare', { type: 'button', onclick: undated }, `${count(counts.undated)} without a date`) : `${count(counts.undated)} without a date`));
}

const last = ({ all, now }) => Math.max(...[...all, ...now].map(([year]) => year));

function fields(years, choose) {
  const field = (label, value) => h('input.field', { type: 'number', min: 1, max: 9999, value: value ?? '', 'aria-label': `${label} year`, placeholder: label });
  const from = field('From', years?.[0]), to = field('To', years?.[1]);
  return h('form.span', { onsubmit: event => { event.preventDefault(); choose(...typed(from.value, to.value)); } }, from, to, h('button.btn', { type: 'submit' }, 'Set'),
    years && h('button.btn.bare', { type: 'button', onclick: () => choose(null, null) }, 'All'));
}
