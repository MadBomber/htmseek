// What the documents name, and when: a square for each name and span of years,
// darker the more documents it stands for. A click narrows to both.
import { h } from '../ui.js';
import { INK, DIM, capital, count, fit } from './parts.js';

export const spanned = ([from, to], short = false) => {
  const year = number => short ? `’${String(number).slice(-2)}` : `${number}`;
  return from === to ? year(from) : `${year(from)}${short ? '–' : ' to '}${year(to)}`;
};
const colour = place => place ? `var(--c${place})` : 'var(--entity)';

export function cells({ grid }) {
  const most = Math.max(1, ...grid.rows.flatMap(row => row.cells));
  return grid.rows.flatMap(row => row.cells.map((number, at) => {
    const [from, to] = grid.spans[at];
    return { name: row.text, filter: row.filter, kind: row.label, from, to, at, count: number, share: number ? .18 + .57 * number / most : .05, colour: colour(row.place) };
  }));
}

/** The search for one square: both, in one step */
export const both = (query, filter, from, to) => query.with(filter).inYears(from, to);

export function gridChart(documents) {
  const narrow = (context, filter, from, to) => context.go(both(context.query, filter, from, to));
  return {
    name: 'grid', title: 'What they name, and when', about: 'A square narrows to the name and to its years.',
    empty: ({ grid }) => !grid,
    says: ({ grid, total }) => `${grid.rows[0].text} is named in the most, ${count(grid.rows[0].total)} of ${count(total)} ${documents}.`,
    extra: ({ grid }) => h('p.key', [...new Map(grid.rows.map(row => [row.label, row.place]))].map(([label, place]) =>
      h('span', h('i', { style: `background:${colour(place)}` }), label))),
    spec({ data, width }) {
      const { rows, spans } = data.grid, room = Math.min(220, width * .34), wide = width - room - 16, narrow = wide / spans.length < 84;
      const labels = Object.fromEntries(spans.map((span, at) => [at, spanned(span, narrow)]));
      const x = { field: 'at', type: 'ordinal', title: null, scale: { domain: spans.map((_s, at) => at), paddingInner: .08, paddingOuter: 0 },
        axis: { orient: 'top', labelAngle: narrow && wide / spans.length < 44 ? -90 : 0, labelExpr: `(${JSON.stringify(labels)})[datum.value]`, ticks: false, domain: false } };
      const names = Object.fromEntries(rows.map(row => [row.filter, fit(row.text, room - 10)]));
      const y = { field: 'filter', type: 'nominal', title: null, scale: { domain: rows.map(row => row.filter), paddingInner: .1, paddingOuter: 0 },
        axis: { labelExpr: `(${JSON.stringify(names)})[datum.value]`, labelColor: INK, labelLimit: room, minExtent: room, maxExtent: room, labelPadding: 8, ticks: false, domain: false } };
      const tooltip = [{ field: 'name', title: 'title' }, { field: 'kind', title: 'Kind' }, { field: 'from', title: 'From' }, { field: 'to', title: 'To' }, { field: 'count', title: capital(documents) }];
      return {
        width: wide, height: { step: 28 }, data: { name: 'cells' }, datasets: { cells: cells(data) },
        layer: [
          { mark: { type: 'rect', cornerRadius: 3, cursor: 'pointer' }, encoding: { x, y, color: { field: 'colour', type: 'nominal', scale: null, legend: null }, fillOpacity: { field: 'share', type: 'quantitative', scale: null }, tooltip } },
          { transform: [{ filter: 'datum.count > 0' }], mark: { type: 'text', fontSize: 11, color: INK, cursor: 'pointer' }, encoding: { x, y, text: { field: 'count' }, tooltip } }
        ]
      };
    },
    click: (datum, context) => datum.count > 0 && narrow(context, datum.filter, datum.from, datum.to),
    table: ({ grid }, context) => ({
      head: ['Name', ...grid.spans.map(span => spanned(span))],
      rows: grid.rows.map(row => [row.text, ...row.cells.map((number, at) => number
        ? h('button.link', { type: 'button', 'aria-label': `${row.text}, ${spanned(grid.spans[at])}: ${count(number)}`, onclick: () => narrow(context, row.filter, ...grid.spans[at]) }, count(number))
        : '')])
    })
  };
}
