// How much of a search the Graph tab draws: the first so many of its documents, and the most shared of what they
// share. The reader chooses both above the picture. It says what this reader and this computer can do with a picture and
// nothing about a search, so the browser keeps it (localStorage), and the address of the search does not have it. What is
// offered comes with the drawing (Htmseek::Drawing::Size), and so does what is drawn when nothing was chosen.
import { count, h } from '../ui.js';

export const KEY = 'htmseek-graph';
export const ALL = 'all'; // as many documents as anybody may choose

const number = value => Number.isInteger(value) && value > 0 && value < 1e6 ? value : null;

/** What is kept, as it may be used: { documents, shared }, each a number, or ALL for the documents; null: not chosen */
export function read(text) {
  let kept = {};
  try { kept = JSON.parse(text || '{}') ?? {}; } catch { kept = {}; }
  return { documents: kept.documents === ALL ? ALL : number(kept.documents), shared: number(kept.shared) };
}

// A browser that keeps nothing (a private window may refuse) has what is chosen as long as the page lasts
const store = () => { try { return globalThis.localStorage ?? null; } catch { return null; } };
let now = null;

/** @returns { documents, shared } as read() gives it */
export function size() {
  if (now) return now;
  let text = null;
  try { text = store()?.getItem(KEY); } catch { text = null; }
  return now = read(text);
}

/** Changes one of them or both, for this page and for every later one of this browser */
export function keep(change) {
  now = read(JSON.stringify({ ...size(), ...change }));
  try { store()?.setItem(KEY, JSON.stringify(now)); } catch { /* it holds for this page */ }
  return now;
}

// Another window of this browser changed it: the next drawing is of that size
globalThis.addEventListener?.('storage', event => { if (event.key === KEY || event.key === null) now = null; });

/** As an address says it: 'documents=120&shared=60'; '' when nothing was chosen */
export const asked = (chosen = size()) => Object.entries(chosen).filter(([, value]) => value != null).map(([name, value]) => `${name}=${value}`).join('&');

const ORDER = { best: 'best match first', newest: 'newest first', oldest: 'oldest first' };

/** One list to choose from. options: [{ value, text }]; now: the value that holds */
const list = (label, options, now, choose) => h('select.field', { 'aria-label': label, onchange: event => choose(event.target.value) },
  options.map(({ value, text }) => h('option', { value: String(value), selected: value === now }, text)));

/** What can be chosen of the documents. The last is all of them, or as many as anybody may choose; that is what is kept
 *  of it, so that the next search is drawn whole too */
export function documentChoices({ choices, total, exact }) {
  const last = choices.documents.at(-1);
  return choices.documents.map(one => one === last ? { value: ALL, text: one >= total && exact ? 'all' : `the first ${count(one)}` } : { value: one, text: `the first ${count(one)}` });
}

const sharing = ({ shared, left_out }) => shared.length + left_out;

/** What can be chosen of the things they share. The last is enough for all of them, when there are not too many */
export const sharedChoices = drawing => drawing.choices.shared.map(one => ({ value: one, text: one >= sharing(drawing) ? 'all' : count(one) }));

/** The sentence above the picture, with a list for each number that can be chosen; null when there is nothing to choose.
 *  @param wording  what the documents are called
 *  @param choose   called with { documents } or { shared } */
export function chooser(drawing, wording, choose) {
  const { choices, total, exact, limit, sort, shared_limit } = drawing;
  if (!choices?.documents.length && !choices?.shared.length) return null;
  const documents = documentChoices(drawing), shared = sharedChoices(drawing), all = choices.documents.at(-1);
  return h('p.size', 'Draw ', documents.length
    ? [list(`How many ${wording} to draw`, documents, limit >= all ? ALL : limit, value => choose({ documents: value === ALL ? ALL : Number(value) })),
      ` of ${exact ? '' : 'more than '}${count(total)} ${wording}${ORDER[sort] ? `, ${ORDER[sort]}` : ''}`]
    : `all ${count(total)} ${wording}`,
  shared.length > 0 && [documents.length ? ', and ' : ' and ', list('How many shared things to draw', shared, shared.findLast(one => one.value <= shared_limit)?.value ?? shared[0].value, value => choose({ shared: Number(value) })),
    ` of the ${count(sharing(drawing))} things they share`], '.');
}
