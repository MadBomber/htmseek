// The values of one facet, or the terms of one level, as bars. A click narrows by it.
import { h } from '../ui.js';
import { called } from '../search/trail.js';
import { ARTICLE, TAG, INK, DIM, capital, count, fit } from './parts.js';

const titled = ({ label, under }) => capital(under ? `${label} in ${called(`term..${under}`)}` : label);

export function valuesChart(group, documents) {
  const color = group.of.startsWith('term.') ? TAG : ARTICLE;
  return {
    name: group.of, title: titled(group),
    empty: ({ values }) => !values.length,
    says: ({ values, total, more, widens }) => {
      const named = values.filter(v => !v.filter?.startsWith('facet.lacks.')); // "none has the most" says something else
      const top = (named.length ? named : values).reduce((a, b) => b.count > a.count ? b : a);
      const part = widens ? `. These are counted as if no ${group.label} were chosen: choosing another adds it.` : ` of ${count(total)} ${documents}.`;
      return `${top.text} has the most, ${count(top.count)}${part}${more ? ` These are the ${count(values.length)} most frequent.` : ''}`;
    },
    spec({ data, width }) {
      const { values } = data, room = Math.min(220, width * .42), names = Object.fromEntries(values.map(v => [v.filter, fit(v.text, room - 10)]));
      const chosen = values.some(v => v.on);
      const y = { field: 'filter', type: 'nominal', title: null, scale: { domain: values.map(v => v.filter), paddingInner: .3, paddingOuter: .1 },
        axis: { labelExpr: `(${JSON.stringify(names)})[datum.value]`, labelColor: INK, labelLimit: room, minExtent: room, maxExtent: room, labelPadding: 8, ticks: false, domain: false } };
      const x = { field: 'count', type: 'quantitative', axis: null, scale: { domain: [0, Math.max(...values.map(v => v.count))], nice: false } };
      const opacity = chosen ? { condition: { test: 'datum.on', value: 1 }, value: DIM } : { value: 1 };
      const tooltip = [{ field: 'text', title: 'title' }, { field: 'count', title: capital(documents) }];
      return {
        width: Math.max(60, width - room - 56), height: { step: 26 }, data: { name: 'rows' }, datasets: { rows: values },
        layer: [
          { mark: { type: 'bar', color, cursor: 'pointer' }, encoding: { x, y, opacity, tooltip } },
          { mark: { type: 'text', align: 'left', dx: 7, cursor: 'pointer' }, encoding: { x, y, text: { field: 'count' }, tooltip } }
        ]
      };
    },
    click: (datum, context) => datum.filter && context.narrow(datum.filter),
    table: ({ values }, context) => ({ head: [capital(group.label), capital(documents)], rows: values.map(v =>
      [h('button.link', { type: 'button', 'aria-pressed': String(v.on), onclick: () => context.narrow(v.filter) }, v.text), v.count]) })
  };
}
