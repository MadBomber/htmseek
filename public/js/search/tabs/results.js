// Results: a page of the documents, the best first, and below them what is close in meaning.
// Step 4.2 draws it; this is a plain list.
import { count, day, h } from '../../ui.js';

const SORTS = { '': 'Best first', newest: 'Newest first', oldest: 'Oldest first' };

let element, state, signal;

export function mount(place, given) {
  element = place;
  ({ state, signal } = given);
}

export function update({ query, answer }) {
  if (!answer) return; // what is there stays, and fades
  const close = h('section.close', { hidden: true });
  element.replaceChildren(...[
    answer.suggestions.length > 0 && h('p.further', 'Narrow further: ', answer.suggestions.map(one => h('button.sug', { type: 'button', title: one.of, onclick: () => state.narrow(one.filter) }, one.text, h('span.num', count(one.count))))),
    answer.total > 1 && h('p.sorts', Object.entries(SORTS).filter(([sort]) => sort || query.words || query.filters.some(filter => filter.startsWith('like.'))).map(([sort, text]) => h('a', { href: state.href({ query: query.sortedBy(sort) }), 'aria-current': answer.sort === (sort || 'best') && 'true' }, text)),
      query.sort && answer.sort !== query.sort && h('span.quiet', 'There are too many to sort them all by date.')),
    answer.hits.length ? h('ol.hits', answer.hits.map(hit)) : h('div.empty', h('h2', answer.total ? 'There is no such page' : 'Nothing matches all of that'), h('p', 'Take something away above, or use other words.')),
    pages(query, answer), close
  ].filter(Boolean));
  if (answer.meaning.offered) near(close, query);
}

const passage = pieces => h('p.passage', pieces.map(([text, found]) => found ? h('mark', text) : text));

function hit(one) {
  const about = [one.venue, one.date && day(one.date), one.piece && `part ${one.piece} of ${one.pieces}`].filter(Boolean).join(', ');
  // A click on another document while one is open is no step of its own
  const open = event => {
    if (event.metaKey || event.ctrlKey || event.shiftKey) return;
    event.preventDefault();
    state.go({ open: one.id }, { replace: state.now().open !== null });
  };
  return h('li.hit', h('h3', h('a', { href: state.href({ open: one.id }), onclick: open }, one.title)),
    h('p.about', about, one.address && [about && ', ', h('a', { href: one.address, target: '_blank', rel: 'noopener' }, 'the source')]), passage(one.passage),
    one.marks.length > 0 && h('p.marks', one.marks.map(mark => h('button.sug', { type: 'button', title: `${mark.of}: narrow by it`, onclick: () => state.narrow(mark.filter) }, mark.text))));
}

function pages(query, { page, pages: all }) {
  if (all < 2) return null;
  const to = (number, text) => number >= 1 && number <= all ? h('a.btn', { href: state.href({ query: query.onPage(number) }) }, text) : null;
  return h('nav.pages', { 'aria-label': 'Pages' }, to(page - 1, 'Before'), h('span', `Page ${count(page)} of ${count(all)}`), to(page + 1, 'Next'));
}

/** A model is asked for these, so they come later, or not at all */
async function near(place, query) {
  try {
    const { hits } = await state.ask('/api/close', query, { signal });
    if (!hits.length || !place.isConnected) return;
    place.append(h('header', h('h2', `Close in meaning (${count(hits.length)})`), h('p.quiet', 'These do not have the words.'),
      h('button.btn', { type: 'button', onclick: () => state.go({ query: query.byMeaning(true) }) }, 'Take them in')), h('ol.hits', hits.map(hit)));
    place.hidden = false;
  } catch { /* the list is left out */ }
}
