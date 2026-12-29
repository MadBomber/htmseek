// The rail: which of its entries is the page that is open, and where its Ask leads. The rail itself
// comes from the server (app/views/shared/_rail).

/** @param now { view, tab } of state.js
 *  @returns the name of the entry. The tab Ask of a search has an entry of its own */
export const entryOf = ({ view, tab }) => view === 'search' && tab === 'ask' ? 'ask' : view;

/** Where the entry Ask leads: to the tab Ask of the search that is open, so that the question is about
 *  what was found. From any other page it is about the whole collection.
 *  @param href of state.js: the address after a change */
export const askFrom = (now, href) => now.view === 'search' ? href({ tab: 'ask', open: null }) : '#/ask';

/** @param links the entries of HTMseek's views: elements with the id rail-<name>
 *  @param href of state.js */
export function mark(links, now, href) {
  const here = `rail-${entryOf(now)}`;
  for (const link of links) {
    if (link.id === here) link.setAttribute('aria-current', 'page'); else link.removeAttribute('aria-current');
    if (link.id === 'rail-ask') link.hash = askFrom(now, href);
  }
}
