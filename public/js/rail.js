// The rail: which of its entries is the page that is open. The rail itself comes from the server
// (app/views/shared/_rail).

/** @param now { view, tab } of state.js
 *  @returns the name of the entry. The tab Ask of a search has an entry of its own */
export const entryOf = ({ view, tab }) => view === 'search' && tab === 'ask' ? 'ask' : view;

/** @param links the entries of HTMseek's views: elements with the id rail-<name> */
export function mark(links, now) {
  const here = `rail-${entryOf(now)}`;
  for (const link of links) link.toggleAttribute('aria-current', link.id === here);
}
