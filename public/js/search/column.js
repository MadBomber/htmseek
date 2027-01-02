// The column: how the documents spread, and what one can narrow by
import { h } from '../ui.js';
import { fold } from './folds.js';
import { called } from './trail.js';
import { group, row } from './values.js';
import { yearsChart } from './years.js';

const NO_DATE = 'facet.lacks.date'; // what a document does not have is a filter as any other

let element, state;

export function mount(place, given) {
  element = place;
  state = given.state;
}

export function update({ query, answer }) {
  const choose = filter => state.narrow(filter);
  if (!answer) {
    // The lines stay, without their counts, and show what is chosen now; at first there is nothing else
    for (const line of element.querySelectorAll('[data-filter]')) line.setAttribute('aria-pressed', String(query.has(line.dataset.filter)));
    if (!element.children.length && query.filters.length) element.append(h('section', h('h3', 'Chosen'), h('ul', query.filters.map(filter => h('li', row({ text: called(filter), filter, on: true }, { choose }))))));
    return;
  }
  const { years, facets, terms, names } = answer.counts, how = { choose, ask: path => state.ask(path) };
  const chart = yearsChart(years, { years: query.years, choose: (from, to) => state.go({ query: state.now().query.inYears(from, to) }), undated: () => choose(NO_DATE) });
  element.replaceChildren(...[chart && fold({ key: 'years', title: 'Years', chosen: query.years ? 1 : 0 }, chart), ...[...facets, ...terms, ...names].map(each => group(each, how, fold))].filter(Boolean));
}
