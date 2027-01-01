// The numbers of a chart as a table. The tooltip of a mark is for the mouse only, so whatever it says stands in a
// table too, for the keyboard, a finger and a screen reader. A chart of the Distributions tab has its own way to
// it, the button Table (observatory/figure.js); every other chart has it under the picture, to be opened:
//
//   numbersOf(spec, 'Articles by year', { choose: row => () => … })   nothing when no mark of the spec has a tooltip
import { h, plural } from './ui.js';

/** @param table  { head, rows, note }: a cell is text, a number or an element; a column of numbers stands at the right */
export function tableOf({ head, rows, note }, title) {
  const numeric = head.map((_name, i) => rows.length > 0 && rows.every(row => typeof row[i] === 'number' || row[i] === ''));
  const cell = (tag, value, i) => h(numeric[i] ? `${tag}.num` : tag, tag === 'th' ? { scope: 'col' } : {}, value instanceof Node ? value : String(value));
  return h('div.table', { tabIndex: 0, role: 'region', 'aria-label': `${title} as a table` }, h('table.data', h('thead', h('tr', head.map((name, i) => cell('th', name, i)))),
    h('tbody', rows.map(row => h('tr', row.map((value, i) => cell('td', value, i)))))), note && h('p.quiet', note));
}

/** What the tooltips of a chart say, mark by mark: read from its specification, so the two never differ.
 *  @param spec  Vega-Lite with its rows in it; the tooltip may be that of a layer
 *  @returns { head: [String], data: [row], rows: [[value]] }, or null when no mark has a tooltip with fields */
export function told({ data, encoding = {}, layer = [] }) {
  const fields = encoding.tooltip, rows = data?.values;
  if (Array.isArray(fields) && Array.isArray(rows)) {
    return { head: fields.map(({ field, title }) => title ?? field), data: rows, rows: rows.map(row => fields.map(({ field }) => row[field] ?? '')) };
  }
  for (const one of layer) {
    const found = told({ ...one, data: one.data ?? data });
    if (found) return found;
  }
  return null;
}

/** The table under a chart. It is made when it is opened: a chart may have a thousand marks.
 *  @param choose  gives what a press on a row does, as the click on its mark does, or nothing; its first cell is a button then
 *  @returns Element or null */
export function numbersOf(spec, title, { choose = () => null } = {}) {
  const found = told(spec);
  if (!found?.rows.length) return null;
  const pressed = (row, at) => {
    const act = choose(found.data[at]), [first, ...rest] = row;
    return act ? [h('button.link', { type: 'button', onclick: act }, String(first)), ...rest] : row;
  };
  const el = h('details.numbers', { ontoggle: () => { if (el.open && el.children.length === 1) el.append(tableOf({ head: found.head, rows: found.rows.map(pressed) }, title)); } },
    h('summary', `The numbers as a table, ${plural(found.rows.length, 'row')}`));
  return el;
}
