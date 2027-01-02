// The sections of the column, each of which opens and closes. All are closed at first, so that the reader sees what
// there is to narrow by. The column is drawn anew with every step, and a section that was opened is open again then.
import { h } from '../ui.js';

const opened = new Set(); // as long as the page lasts

/** @param key     what the section is known by from one drawing to the next
 *  @param chosen  how many of its values narrow the search: a closed section says it
 *  @param kept    the keys of those that are open */
export function fold({ key, title, chosen = 0 }, content, kept = opened) {
  return h('details.fold', { 'data-of': key, open: kept.has(key), ontoggle: event => remember(key, event.currentTarget.open, kept) },
    h('summary', h('h3', title), chosen > 0 && h('span.chosen', `${chosen} chosen`)), content);
}

/** Keeps whether the section is open */
export function remember(key, open, kept = opened) { if (open) kept.add(key); else kept.delete(key); }
