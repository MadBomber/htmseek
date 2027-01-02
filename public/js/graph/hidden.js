// What the reader took out of the picture so that it is easier to read: whole kinds of what is shared, the arrows between
// documents, and single things. It changes what is drawn and never what is found, and no document goes. It holds for a
// search as long as the page lasts: another search begins with everything, and the way back to this one finds it as it was.

import { few } from './asked.js';

/** The arrows from one document to another, as a kind */
export const LINKS = 'link';

/** What a shared thing is, as it is hidden by */
export const kindOf = ({ kind, group }) => `${kind} ${group}`;

export class Hidden {
  constructor({ kinds = [], things = [] } = {}) {
    this.kinds = new Set(kinds);
    this.things = new Set(things); // their filters
    this.asked = null; // whether the search itself is shown, when the reader said so; null: as it is from the start
  }

  /** Of what a file has, which may be anything */
  static read(kept) {
    const texts = list => Array.isArray(list) ? list.filter(one => typeof one === 'string') : [];
    return new Hidden({ kinds: texts(kept?.kinds), things: texts(kept?.things) });
  }

  kind(key) { toggle(this.kinds, key); }
  thing(filter) { toggle(this.things, filter); }
  clear() { this.kinds.clear(); this.things.clear(); this.asked ||= null; }

  /** Whether the search itself is a point of the picture, see asked.js */
  asks(drawing) { return this.asked ?? few(drawing); }

  /** Takes the search itself out of the picture, or puts it in */
  ask(drawing) { const to = !this.asks(drawing); this.asked = to === few(drawing) ? null : to; }

  has(thing) { return this.kinds.has(kindOf(thing)) || this.things.has(thing.filter); }

  /** The drawing without what is hidden. All documents stay, also one that nothing joins any more */
  of(drawing) {
    const { shared, links = [] } = drawing;
    return { ...drawing, shared: shared.filter(one => !this.has(one)), links: this.kinds.has(LINKS) ? [] : links };
  }

  /** What is hidden of a drawing, in words: the kinds first */
  names({ shared, links = [] }) {
    const kinds = new Map(shared.filter(one => this.kinds.has(kindOf(one))).map(one => [kindOf(one), one.label]));
    return [...kinds.values(), ...(links.length && this.kinds.has(LINKS) ? ['Leads to'] : []),
      ...shared.filter(one => this.things.has(one.filter) && !this.kinds.has(kindOf(one))).map(one => one.text)];
  }

  toJSON() { return { kinds: [...this.kinds], things: [...this.things] }; }
}

const toggle = (set, one) => { if (!set.delete(one)) set.add(one); };

const searches = new Map();

/** What is hidden of a search. The order and the page make no other search */
export function hiddenOf(query) {
  const key = query.sortedBy(null).onPage(1).toString();
  if (!searches.has(key)) searches.set(key, new Hidden());
  return searches.get(key);
}
