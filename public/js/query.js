// What is searched for, as it stands in the address: the twin of lib/htmseek/query.rb,
// held to it by test/fixtures/queries.json. No DOM and no fetch. A query never
// changes; each method gives a new one, and every change but that of the page goes
// back to page 1.

const LONGEST = 4000, LONGEST_WORDS = 300, LONGEST_VALUE = 500, MOST_FILTERS = 20, LAST_YEAR = 9999;
const NUMBER = '[1-9]\\d{0,17}';
const KEYS = { facet: /^[a-z][a-z0-9_]*$/, term: /^$/, name: /^[\p{L}\p{N}_]*$/u, like: /^$/, only: /^$/ };
const VALUES = { like: new RegExp(`^${NUMBER}$`), only: new RegExp(`^${NUMBER}(-${NUMBER}){0,99}$`) };
const YEARS = /^(?:([1-9]\d{0,3})|([1-9]\d{0,3})?-([1-9]\d{0,3})?)$/;
const SPACE = /[\s\u0085]+/g; // with \u0085 the same as in Ruby
const SORTS = ['newest', 'oldest'];

const size = text => [...text].length; // characters, not the halves that .length counts
const bytes = text => new TextEncoder().encode(text).length;
const squished = text => text.replace(SPACE, ' ').replace(/^ | $/g, '');
const escaped = text => new URLSearchParams([['', text]]).toString().slice(1);
const isLike = filter => filter.startsWith('like.');

/** 'facet.room.hall': a filter, the same text as in the address */
export const filter = (kind, key, value) => `${kind}.${key ?? ''}.${value}`;

/** 'facet.room.hall' => { kind: 'facet', key: 'room', value: 'hall' }; the value may have dots */
export const parts = text => {
  const [kind, key = '', ...value] = text.split('.');
  return { kind, key, value: value.join('.') };
};

const readable = text => {
  const { kind, key, value } = parts(text);
  return Object.hasOwn(KEYS, kind) && KEYS[kind].test(key) && value !== '' && size(value) <= LONGEST_VALUE && (VALUES[kind]?.test(value) ?? true);
};

const written = years => {
  const [from, to] = years;
  return from === to ? `${from}` : `${from ?? ''}-${to ?? ''}`;
};

export class Query {
  constructor({ words = null, filters = [], years = null, meaning = false, sort = null, page = 1, dropped = [] } = {}) {
    Object.assign(this, { words, filters: Object.freeze([...filters]), years, meaning, sort, page, dropped: Object.freeze([...dropped]) });
    Object.freeze(this);
  }

  toString() { return [...this.#inOrder(this.filters.map(escaped)), ...(this.page > 1 ? [`p=${this.page}`] : [])].join('&'); }

  /** The same for every way to write the same search, whatever the page */
  fingerprint() { return this.#inOrder(this.filters.map(escaped).sort()).join('&'); }

  equals(other) { return this.page === other?.page && this.fingerprint() === other.fingerprint(); }

  has(filter) { return this.filters.includes(filter); }

  /** Another filter has no place any more */
  get isFull() { return this.filters.length >= MOST_FILTERS; }

  /** A document it shall be like takes the place of the one before. Nothing changes when it is full */
  with(filter) {
    if (this.has(filter)) return this;
    const others = isLike(filter) ? this.filters.filter(each => !isLike(each)) : this.filters;
    return others.length < MOST_FILTERS ? this.#changed({ filters: [...others, filter] }) : this;
  }

  without(filter) { return this.has(filter) ? this.#changed({ filters: this.filters.filter(each => each !== filter) }) : this; }

  toggle(filter) { return this.has(filter) ? this.without(filter) : this.with(filter); }

  search(words) { return this.#changed({ words: [...squished(words ?? '')].slice(0, LONGEST_WORDS).join('').trimEnd() || null }); }

  /** null at one end: open. null at both: all years */
  inYears(from, to) { return this.#changed({ years: from == null && to == null ? null : [from ?? null, to ?? null] }); }

  byMeaning(on) { return this.#changed({ meaning: Boolean(on) }); }

  sortedBy(sort) { return this.#changed({ sort: SORTS.includes(sort) ? sort : null }); }

  onPage(page) { return this.#changed({ page }); }

  clear() { return new Query(); }

  get isEmpty() { return this.words === null && !this.filters.length && !this.years; }

  #changed(changes) { return new Query({ ...this, dropped: [], page: 1, ...changes }); }

  #inOrder(filters) {
    return [
      ...(this.words === null ? [] : [`q=${escaped(this.words)}`]), ...filters.map(each => `f=${each}`),
      ...(this.years ? [`y=${written(this.years)}`] : []), ...(this.meaning ? ['m=1'] : []), ...(this.sort ? [`s=${this.sort}`] : [])
    ];
  }
}

// name => reads the text of a field; undefined: that is no such field
const FIELDS = {
  q: text => { const words = squished(text); return size(words) > LONGEST_WORDS ? undefined : { words: words || null }; },
  y: text => {
    const [, only, first, last] = YEARS.exec(text) ?? [];
    if (only) return { years: [Number(only), Number(only)] };
    if (!first && !last || Number(first ?? 1) > Number(last ?? LAST_YEAR)) return undefined;
    return { years: [first ? Number(first) : null, last ? Number(last) : null] };
  },
  m: text => text === '1' ? { meaning: true } : undefined,
  s: text => SORTS.includes(text) ? { sort: text } : undefined,
  p: text => /^[1-9]\d{0,5}$/.test(text) ? { page: Number(text) } : undefined
};

const decoded = text => {
  try {
    const plain = decodeURIComponent(text.replaceAll('+', ' '));
    return plain.includes('\0') ? null : plain;
  } catch { return null; }
};

const addFilter = (found, text) => {
  if (found.filters.includes(text)) return true;
  if (!readable(text) || found.filters.length === MOST_FILTERS || isLike(text) && found.filters.some(isLike)) return false;
  return Boolean(found.filters.push(text));
};

const addField = (found, seen, name, text) => {
  if (seen.has(name)) return false;
  seen.add(name);
  const field = text === '' ? {} : FIELDS[name](text);
  return Boolean(field && Object.assign(found, field));
};

/** Never throws: what cannot be read is left out, and stands in .dropped */
export function read(string) {
  const found = { filters: [], dropped: [] }, seen = new Set();
  let length = -1;
  for (const pair of String(string ?? '').split('&').filter(Boolean)) {
    length += bytes(pair) + 1;
    const [name, value = ''] = pair.split(/=(.*)/s).map(decoded);
    const fits = length <= LONGEST && name !== null && value !== null;
    if (fits && name !== 'f' && !Object.hasOwn(FIELDS, name)) continue;
    if (!fits || !(name === 'f' ? addFilter(found, value) : addField(found, seen, name, value))) found.dropped.push(value ?? pair);
  }
  return new Query(found);
}
