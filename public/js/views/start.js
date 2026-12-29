// Where one arrives: a field to search with, and what the collection holds, of which every bar
// begins a search. There is no search here yet, so all of it is about the whole collection.
import { get, manifest } from '../api.js';
import { Query } from '../query.js';
import { examples } from '../search/start.js';
import { group } from '../search/values.js';
import { yearsChart } from '../search/years.js';
import * as state from '../state.js';
import { capital, count, day, h, loading, thing } from '../ui.js';

export const title = 'Start';

const DOCUMENTS = manifest.wording?.documents || 'documents';
const FIRST = 7;  // values of each kind
const NEWEST = 5;

const search = query => state.go({ tab: 'results', query, open: null });

/** What is drawn of an answer about everything: the kinds of values that tell documents apart */
export const groupsOf = ({ facets, terms, names }, first = FIRST) => [...facets, ...terms, ...names]
  .filter(({ values }) => values.length > 1 || values.some(value => value.below))
  .map(each => ({ ...each, values: each.values.slice(0, first), more: each.more || each.values.length > first }));

export async function mount(root, ctx) {
  const input = h('input.field', { type: 'search', name: 'q', placeholder: 'Words, or a name', 'aria-label': 'Words', autocomplete: 'off', maxLength: 300 });
  const about = h('p.about'), rest = h('div.rest');
  root.append(h('div.page',
    h('div.hero', h('h1', 'What are you looking for?'), about,
      h('form.words', { role: 'search', onsubmit: event => { event.preventDefault(); search(new Query().search(input.value)); } }, input, h('button.btn.primary', { type: 'submit' }, 'Search')),
      examples(text => search(new Query().search(text)))),
    rest));
  if (matchMedia('(pointer: fine)').matches) input.focus({ preventScroll: true });

  const answer = await loading(rest, state.ask('/api/results', new Query(), { signal: ctx.signal }));
  if (ctx.signal.aborted) return;
  if (answer.of === 0) { ctx.empty(); return; }
  about.replaceChildren(h('b.num', count(answer.total)), ` ${DOCUMENTS} in ${manifest.collection.name}. Search, then narrow until you have what you need.`);
  const newest = h('section.panel.newest', { hidden: true });
  rest.append(...drawn(answer, newest));
  const { title: heading, hits } = await newestOf(answer, query => state.ask('/api/results', query, { signal: ctx.signal })).catch(() => ({ hits: [] })); // the page is whole without them
  if (ctx.signal.aborted || !hits.length) return;
  newest.append(h('h3', heading), h('ul', hits.map(hit => h('li', thing('article', hit.id, hit.title), h('small', [hit.venue, hit.date && day(hit.date)].filter(Boolean).join(', '))))));
  newest.hidden = false;
}

/** The newest documents, of those that have a date, or the latest to arrive when none has. When there are too many to sort them all, what is
 *  asked for has a span of years, which leaves out the others.
 *  @param ask(query)  gives an answer
 *  @returns { title, hits } */
export async function newestOf(answer, ask, first = NEWEST) {
  const years = answer.counts.years.all.map(([year]) => year);
  if (!years.length) return { title: 'The latest to arrive', hits: answer.hits.slice(0, first) };
  const { hits } = answer.sort === 'newest' ? answer : await ask(new Query().inYears(Math.min(...years), Math.max(...years)));
  return { title: 'The newest', hits: hits.filter(hit => hit.date).slice(0, first) };
}

function drawn({ counts }, newest) {
  const how = { choose: filter => search(new Query().with(filter)), ask: path => get(path) };
  const chart = yearsChart(counts.years, { tall: true, what: DOCUMENTS, choose: (from, to) => search(new Query().inYears(from, to)) });
  return [
    h('header.sub', h('h2', 'Or start from what is here'), h('p.quiet', 'Every bar starts a search. '), h('a', { href: state.href({ tab: 'results', query: new Query(), open: null }) }, `All ${DOCUMENTS}`)),
    h('div.ways',
      chart && h('section.panel.wide', h('h3', `${capital(DOCUMENTS)} by year`), chart),
      groupsOf(counts).map(each => h('div.panel', group(each, how))),
      newest
    )
  ];
}
