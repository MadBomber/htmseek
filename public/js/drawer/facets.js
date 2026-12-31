// What a document says of itself, as its source declared it
import { filter } from '../state.js';

/** The facets that are not said elsewhere: where it appeared and the people are above.
 *  @returns { links: those with an address, said: the others, each with a label and its values } */
export function facetsOf({ facets, venue, people: names }) {
  const words = facet => facet.values.map(value => value.text), above = [[venue], names].map(list => list.join('\n'));
  const own = facets.filter(facet => !above.includes(words(facet).join('\n')));
  const linked = facet => facet.values.some(value => value.address);
  return { links: own.filter(linked), said: own.filter(facet => !linked(facet)) };
}

const YES = { yes: 'true', no: 'false' };

/** What a value of a facet is in the address; null when nobody can narrow by the facet
 *  @param declared  the facets of the manifest */
export function filterOf(key, text, declared) {
  const facet = declared.find(each => each.key === key);
  return facet?.narrow ? filter('facet', key, facet.type === 'boolean' ? YES[text] ?? text : text) : null;
}
