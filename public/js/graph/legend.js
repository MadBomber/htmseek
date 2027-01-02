// What each sign of the picture stands for.
import { capital, h } from '../elements.js';

const swatch = (kind, token) => h(`i.swatch.${kind}`, { style: { '--of': `var(--${token})` }, 'aria-hidden': 'true' });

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

/** @param wording  what the documents are called   @param joined  whether one of them leads to another */
export const legend = (shared, wording, joined) => h('p.legend', h('span', swatch('document', 'document'), capital(wording)),
  groups(shared).map(one => h('span', swatch(one.kind, one.token), one.label)), joined && h('span', h('i.swatch.link', { 'aria-hidden': 'true' }, '→'), 'Leads to'));
