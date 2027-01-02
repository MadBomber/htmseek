// What each sign of the picture stands for.
import { capital, count, h } from '../elements.js';
import { ASKED } from './asked.js';
import { LINKS, kindOf } from './hidden.js';

const swatch = (kind, token) => h(`i.swatch.${kind}`, { style: { '--of': `var(--${token})` }, 'aria-hidden': 'true' });

const question = () => h('i.swatch.asked', { 'aria-hidden': 'true' }, '?');

/** The things that are shared, by what they are: [{ label, kind, token, things }] in the order of their first one */
export function groups(shared) {
  const made = new Map();
  for (const thing of shared) {
    const key = `${thing.kind} ${thing.group}`;
    if (!made.has(key)) made.set(key, { label: thing.label, kind: thing.kind, token: thing.token, things: [] });
    made.get(key).things.push(thing);
  }
  return [...made.values()];
}

/** @param wording  what the documents are called   @param joined  whether one of them leads to another
 *  @param asked  what the search itself is called, when it is there */
export const legend = (shared, wording, joined, asked = null) => h('p.legend', h('span', swatch('document', 'document'), capital(wording)), asked && h('span', question(), asked),
  groups(shared).map(one => h('span', swatch(one.kind, one.token), one.label)), joined && h('span', h('i.swatch.link', { 'aria-hidden': 'true' }, '→'), 'Leads to'));

/** The same as switches: a click takes a kind out of the picture, and another brings it back. hide(kind): does it.
 *  asks: whether the search itself is shown; null when there is none to show */
export function switches(shared, wording, joined, hidden, hide, asks = null) {
  const one = (key, swatched, label, number, on = !hidden.kinds.has(key)) => h('button.btn', { type: 'button', 'aria-pressed': String(on), onclick: () => hide(key) }, swatched, h('span.label', label), number > 0 && h('span.num', count(number)));
  return h('div.legend.switches', { role: 'group', 'aria-label': 'What is shown in the graph' }, h('span', swatch('document', 'document'), capital(wording)),
    asks !== null && one(ASKED, question(), 'Your search', 0, asks),
    groups(shared).map(group => one(kindOf(group.things[0]), swatch(group.kind, group.token), group.label, group.things.length)),
    joined && one(LINKS, h('i.swatch.link', { 'aria-hidden': 'true' }, '→'), 'Leads to'));
}
