// The trail: what the search is narrowed by, in the order it was added. Each takes itself away
import { manifest } from '../api.js';
import { parts } from '../query.js';
import { capital, count, h } from '../ui.js';
import { tipped } from '../tips.js';

const last = path => path.split(':').at(-1).replaceAll('-', ' ');

/** What a filter is called before the answer has a better name for it */
export function called(filter, facets = manifest.facets ?? []) {
  const { kind, key, value } = parts(filter);
  const label = of => facets.find(each => each.key === of)?.label ?? capital(of);
  return {
    facet: () => key === 'lacks' ? `${label(value)}: none` : `${label(key)}: ${value}`,
    term: () => capital(last(value)), name: () => value,
    like: () => 'Like one document',
    only: () => { const n = value.split('-').length; return n === 1 ? 'Only one document' : `Only ${count(n)} documents`; }
  }[kind]();
}

/** The names that the counts have for what is and can be chosen: { filter: text } */
export function names(answer) {
  const { facets, terms } = answer?.counts ?? { facets: [], terms: [] };
  const all = (groups, text) => groups.flatMap(group => group.values.map(value => [value.filter, text(group, value)]));
  return Object.fromEntries([...all(facets, (group, value) => `${group.label}: ${value.text}`), ...all(terms, (_, value) => value.text)]);
}

export const span = ([from, to]) => from === to ? `${from}` : from == null ? `Until ${to}` : to == null ? `Since ${from}` : `${from} to ${to}`;

/** @param known of names()  @returns [{ text, without }]: what each says, and the search without it */
export function steps(query, known = {}) {
  return [
    query.words && { text: `“${query.words}”`, without: query.search('').byMeaning(false) },
    ...query.filters.map(filter => ({ text: known[filter] ?? called(filter), without: query.without(filter) })),
    query.years && { text: span(query.years), without: query.inYears(null, null) },
    query.meaning && query.words && { text: 'With what is close in meaning', without: query.byMeaning(false) }
  ].filter(Boolean);
}

let known = {}; // while an answer is on its way, a chip keeps the name it had

export function chips(query, answer, state) {
  if (answer) known = names(answer);
  const all = steps(query, known);
  if (!all.length) return [h('p.quiet', 'Nothing narrows it yet.')];
  return [
    ...all.map(({ text, without }) => h('span.chip', text, tipped(h('button', { type: 'button', 'aria-label': `Without ${text}`, onclick: () => state.go({ query: without }) }, '×'), 'Take this away', { standing: true }))),
    h('button.btn.bare', { type: 'button', onclick: () => state.go({ query: query.clear() }) }, 'Start over')
  ];
}
