// What a document says of itself, as its source declared it

/** The facets that are not said elsewhere: where it appeared and the people are above.
 *  @returns { links: those with an address, said: [label, words] of the others } */
export function facetsOf({ facets, venue, people: names }) {
  const words = facet => facet.values.map(value => value.text), above = [[venue], names].map(list => list.join('\n'));
  const own = facets.filter(facet => !above.includes(words(facet).join('\n')));
  const linked = facet => facet.values.some(value => value.address);
  return { links: own.filter(linked), said: own.filter(facet => !linked(facet)).map(facet => [facet.label, words(facet).join(', ')]) };
}
