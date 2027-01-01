// The documents over the years, before those of the whole collection. A bar is
// chosen with a click, several with a drag over them.
import { count, h, plural } from '../ui.js';
import { ARTICLE, SPAN, DIM } from './parts.js';

const covers = (chosen, year) => !chosen || (chosen[0] ?? year) <= year && year <= (chosen[1] ?? year);
const only = (query, year) => query.years?.[0] === year && query.years?.[1] === year;

/** A row for every year from the first to the last: of the collection and of these */
export function yearRows({ now, all }, chosen = null) {
  const these = new Map(now), whole = new Map(all), years = [...these.keys(), ...whole.keys()];
  if (!years.length) return [];
  const first = Math.min(...years);
  return Array.from({ length: Math.max(...years) - first + 1 }, (_none, at) => {
    const year = first + at, number = these.get(year) ?? 0;
    return { year, these: number, all: Math.max(whole.get(year) ?? 0, number), on: covers(chosen, year) };
  });
}

/** The search after a click on one year, or a drag from one to another. The one year that is chosen is let go */
export function pick(query, from, to) {
  if (from !== to) return query.inYears(Math.min(from, to), Math.max(from, to));
  return only(query, from) ? query.inYears(null, null) : query.inYears(from, from);
}

/** Whether a click would leave nothing: one year in which these have nothing, and that is not chosen */
export const leadsNowhere = (query, from, to, these) => from === to && !these && !only(query, from);

export function yearsChart(documents) {
  let held = null; // the year where the mouse went down
  return {
    name: 'years', title: `These ${documents} over time`,
    about: 'In colour: these. Behind them: the whole collection. Click a year, or drag over several.',
    empty: ({ years }) => !years.now.length,
    none: ({ years }) => years.undated ? `None of these ${documents} has a date.` : `There are no ${documents} to show by year.`,
    says({ years, chosen }) {
      // these are counted without the chosen years, so that the bars beside them stay
      const within = years.now.filter(([year]) => covers(chosen, year));
      const most = (within.length ? within : years.now).reduce((a, b) => b[1] > a[1] ? b : a);
      return [`${most[0]} has the most, ${count(most[1])}.`, years.undated ? ` ${plural(years.undated, 'without a date is', 'without a date are')} not shown.` : ''];
    },
    spec({ data, width }) {
      const rows = yearRows(data.years, data.chosen), most = Math.max(...rows.map(r => r.all));
      const x = { field: 'year', type: 'ordinal', title: null, scale: { paddingInner: .2, paddingOuter: 0 },
        axis: { labelAngle: 0, labelOverlap: true, ticks: false, ...(width < 500 ? { labelExpr: "'’' + slice('' + datum.value, 2)" } : {}) } };
      const y = field => ({ field, type: 'quantitative', title: null, scale: { domain: [0, most] }, axis: { tickCount: 3, tickMinStep: 1, format: ',d', domain: false, ticks: false } });
      const opacity = { condition: { test: 'datum.on', value: 1 }, value: DIM };
      const tooltip = [{ field: 'year', title: 'Year' }, { field: 'these', title: 'These' }, { field: 'all', title: 'In the collection' }];
      return {
        width: width - 40, height: 150, data: { name: 'rows' }, datasets: { rows },
        layer: [
          { mark: { type: 'bar', color: SPAN }, encoding: { x, y: y('all'), opacity } },
          { mark: { type: 'bar', color: ARTICLE }, encoding: { x, y: y('these'), opacity } },
          // the whole height of a year can be chosen, also where its bar is small
          { mark: { type: 'bar', opacity: 0, cursor: 'pointer' }, encoding: { x, y: { datum: most }, tooltip } }
        ]
      };
    },
    events: {
      mousedown: datum => {
        held = datum.year ?? null;
        // let go beside the plot, the drag is over. A mark hears its mouseup before the window does
        globalThis.addEventListener?.('mouseup', () => { held = null; }, { once: true });
      },
      mouseup: (datum, context) => {
        if (held != null && datum.year != null && !leadsNowhere(context.query, held, datum.year, datum.these)) context.go(pick(context.query, held, datum.year));
        held = null;
      }
    },
    table({ years, chosen }, context) {
      const rows = yearRows(years, chosen).filter(r => r.all > 0).toReversed();
      return { head: ['Year', 'These', 'In the collection'], rows: rows.map(r =>
        [leadsNowhere(context.query, r.year, r.year, r.these) ? `${r.year}`
          : h('button.link', { type: 'button', onclick: () => context.go(pick(context.query, r.year, r.year)) }, `${r.year}`), r.these, r.all]) };
    }
  };
}
