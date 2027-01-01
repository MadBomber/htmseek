// What the lists of terms are called that the collection's documents are filed under
import { manifest } from './api.js';

const all = manifest.vocabularies ?? [];

/** @param name of a tag's vocabulary  @returns { name, title, item, address } also of one that is not installed any more */
export const vocabulary = name => all.find(one => one.name === name) ?? { name, title: name, item: 'term', address: null };
// "Tags" of the item "tag" says already what its terms are
const sameWord = ({ title, item }) => title.toLowerCase() === `${item}s`.toLowerCase();
/** "MeSH headings", "Tags" */
export const termsOf = one => sameWord(one) ? one.title : `${one.title} ${one.item}s`;
/** What one of them is: "MeSH heading"; null where the title says no more than "tag" */
export const termOf = one => sameWord(one) ? null : `${one.title} ${one.item}`;
/** Where a term is explained, or null */
export const termAddress = ({ address }, code) => address && code ? address.replace('%s', encodeURIComponent(code)) : null;

/** The only one, when there is one: what is of all vocabularies is then called after it. */
export const sole = all.length === 1 ? all[0] : null;
export const some = all.length > 0;
