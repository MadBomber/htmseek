// Results: a page of the documents, the best first, and below them what is close in meaning
import { signedIn } from '../../api.js';
import { parts } from '../../query.js';
import { count, day, h, plural } from '../../ui.js';
import { tipped } from '../../tips.js';
import { colourOf } from '../values.js';

const SORTS = { '': 'Best first', newest: 'Newest first', oldest: 'Oldest first' };
const TOO_MANY = 429;

let element, state, signal;

export function mount(place, given) {
  element = place;
  ({ state, signal } = given);
}

/** Whether to ask for what is close in meaning. A search that takes it in has it among the results:
 *  the answer for its words alone, which is drawn first, would offer it once more */
export const offersNear = (query, answer) => answer.meaning.offered && !query.meaning;

export function update({ query, answer }) {
  if (!answer) return; // what is there stays, and fades
  const offered = offersNear(query, answer), close = h('section.close', { 'aria-live': 'polite', hidden: !offered }), missing = h('p.quiet.missing', { hidden: true });
  element.replaceChildren(...[
    answer.suggestions.length > 0 && h('p.further', 'Narrow further: ', answer.suggestions.map(one => tipped(h('button.sug', { type: 'button', onclick: () => state.narrow(one.filter) }, one.text, h('span.num', count(one.count))), { kind: one.of, title: one.text, act: 'Click to narrow by it' }, { standing: true }))),
    answer.total > 1 && sorts(query, answer), missing,
    answer.hits.length ? h('ol.hits', answer.hits.map(hit)) : nothing(query, answer),
    pages(query, answer), close
  ].filter(Boolean));
  if (offered) near(close, query, answer.total);
  const source = soleSource(query);
  if (source) unfound(missing, source);
}

/** Why there is no result. The words are looked for in the texts alone, which nobody can know who is not told */
export function nothing({ words }, { total }) {
  if (total) return h('div.empty', h('h2', 'There is no such page'), h('p', 'Take something away above, or use other words.'));
  if (!words) return h('div.empty', h('h2', 'Nothing matches all of that'), h('p', 'Take something away above.'));
  return h('div.empty', h('h2', `No text has “${words}” in it`),
    h('p', 'Words are looked for in the titles and the texts, and not in what is only noted beside them, such as who wrote them. What has such a name is offered above, when there is any. Otherwise take something away above, or use other words.'));
}

function sorts(query, answer) {
  const offered = Object.entries(SORTS).filter(([sort]) => sort || query.words || query.filters.some(filter => filter.startsWith('like.')));
  return h('p.sorts', offered.map(([sort, text]) => h('a', { href: state.href({ query: query.sortedBy(sort) }), 'aria-current': answer.sort === (sort || 'best') && 'true' }, text)),
    (!answer.sort || query.sort && answer.sort !== query.sort) && h('span.quiet', 'There are too many to sort them all by date.'));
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
    one.marks.length > 0 && h('p.marks', one.marks.map(mark => tipped(h('button.sug', { type: 'button', style: { '--of': colourOf(mark.filter) }, onclick: () => state.narrow(mark.filter) }, h('i.dot'), mark.text), { kind: mark.of, title: mark.text, act: 'Click to narrow by it' }, { standing: true }))));
}

function pages(query, { page, pages: all }) {
  if (all < 2) return null;
  const to = (number, text) => number >= 1 && number <= all ? h('a.btn', { href: state.href({ query: query.onPage(number) }) }, text) : null;
  return h('nav.pages', { 'aria-label': 'Pages' }, to(page - 1, 'Before'), h('span', `Page ${count(page)} of ${count(all)}`), to(page + 1, 'Next'));
}

// ── close in meaning ──

/** What stands beside the list. Taking it in is a search of its own: it also finds what is as close
 *  but not among the nearest that are listed, and what has a name that the words name.
 *  @param total [number] of the documents that have the words
 *  @param taken { total, exact }: how many there are with these taken in; null: nobody knows */
export const nearSays = (total, taken = null) => `${total ? 'These do not have the words.' : 'No document has all of the words. These are about the same.'} Taking them in ${
  taken ? `gives ${taken.exact ? '' : 'at least '}${plural(taken.total, 'result')}` : 'can bring more than are listed here'}.`;

/** A model is asked for these, so they come later, or not at all: then it says why */
async function near(place, query, total) {
  place.replaceChildren(h('p.looking', 'Looking for what is close in meaning…'));
  try {
    const { hits, trouble } = await state.ask('/api/close', query, { signal });
    if (!place.isConnected) return;
    if (!hits.length) { trouble ? place.replaceChildren(h('p.quiet', silence(null, trouble))) : place.remove(); return; }
    const says = saysOf(total);
    place.replaceChildren(h('header', h('h2', `Close in meaning (${count(hits.length)})`), says,
      h('button.btn', { type: 'button', 'aria-describedby': says.id, onclick: () => state.go({ query: query.byMeaning(true) }) }, 'Take them in')), h('ol.hits', hits.map(hit)));
    numbered(says, query, total);
  } catch (error) {
    if (error.name !== 'AbortError' && place.isConnected) place.replaceChildren(h('p.quiet', silence(error)));
  }
}

/** The sentence, and the room for the one with the number, which lies over it: the longer one is there first,
 *  so nothing moves. The list is read aloud when it comes; the number does not speak up, the button is described by it */
const saysOf = total => h('p.quiet.says', { id: 'close-says' }, h('span', nearSays(total)), h('span', { 'aria-live': 'off' }));

/** Puts the number in when it comes. Without it the sentence stays as it is */
export async function numbered(says, query, total, ask = state.ask) {
  try {
    const { taken_in: taken } = await ask('/api/close/total', query, { signal });
    if (!taken || !says.isConnected) return;
    says.children[1].textContent = nearSays(total, taken);
    says.setAttribute('data-known', '');
  } catch (error) { if (error.name !== 'AbortError') console.error(error); } // the list is right without it
}

/** Why what is close in meaning is not listed */
export function silence(error, trouble = null, known = signedIn) {
  if (trouble) return `What is close in meaning is not listed. ${trouble}`;
  if (error.status === TOO_MANY) return `What is close in meaning is not listed: you have searched a lot in the last minutes. The words are searched as before. Wait a few minutes${known ? '' : ', or sign in'}.`;
  return `What is close in meaning is not listed: ${error.message}`;
}

// ── a source ──

/** The number of the source, when the search is for that and nothing else */
export function soleSource({ words, filters, years }) {
  const { kind, key, value } = parts(filters[0] ?? '');
  return !words && !years && filters.length === 1 && kind === 'facet' && key === 'source' ? value : null;
}

/** Why a source has more documents than are found, in one sentence; nothing when all of them are */
export function missingOf({ waiting, failed, twins }) {
  const why = [
    waiting > 0 && `${plural(waiting, 'waits', 'wait')} to be read into the memory`, failed > 0 && `${count(failed)} could not be read`,
    twins > 0 && `${plural(twins, 'has', 'have')} the same text as another document, which is found instead`
  ].filter(Boolean);
  return why.length ? `This source has ${plural(waiting + failed + twins, 'more document', 'more documents')}: ${why.join(', ')}.` : null;
}

async function unfound(place, source) {
  try {
    const said = missingOf(await state.ask(`/api/documents/unfound?${new URLSearchParams({ source })}`, undefined, { signal }));
    if (!said || !place.isConnected) return;
    place.textContent = said;
    place.hidden = false;
  } catch (error) { if (error.name !== 'AbortError') console.error(error); } // the list is right without it
}
