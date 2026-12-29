// Views that are gone, and links to them that are still about: each leads to what took its place.
import { moved } from './ask/moved.js';
import { searchFor } from './graph/old_address.js';

const words = params => params.get('q') ? `?${new URLSearchParams({ q: params.get('q') })}` : '';

const GONE = {
  ask: (params, query) => moved(query),
  graph: searchFor,                                          // the graph of the whole collection
  knowledge: () => '#/search/graph',                        // the graph of the names
  observatory: () => '#/search/charts',
  compare: params => `#/search/results${words(params)}`,     // each way to search beside the others
  search: (params, query, tab) => params.has('in') && !tab ? GONE.compare(params) : null // #/search?in=…: the ways to search that plugins added
};

/** @param view   of the address, such as 'graph'
 *  @param query  what follows its question mark
 *  @param tab    what follows the view in the address, such as 'graph' of #/search/graph: an old address has none
 *  @returns the address that took its place, or null when the view is still there */
export const placeOf = (view, query = '', tab = '') => Object.hasOwn(GONE, view) ? GONE[view](new URLSearchParams(query), query, tab) : null;
