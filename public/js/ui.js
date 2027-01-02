// Small parts the views are made of.
import { manifest } from './api.js';
import { select } from './bus.js';
import { h, s, count, plural, capital, shorten } from './elements.js';

export { h, s, count, plural, capital, shorten };

// ── Kinds: the same colour and shape everywhere ──
// A colour is var(--name), which follows the theme by itself. What draws on a
// canvas asks token() for the name in `token`.
const kind = (one, many, token) => ({ one, many, token, color: `var(--${token})` });
export const KINDS = {
  article: kind('Article', 'Articles', 'document'),
  proposition: kind('Proposition', 'Propositions', 'proposition'),
  entity: kind('Entity', 'Entities', 'entity'),
  tag: kind('Tag', 'Tags', 'tag'),
  robot: kind('Robot', 'Robots', 'robot')
};

/** The entity types of the collection's domain, each with its place in the
 *  palette, in the order of the places. A type without a place has no colour. */
export const entityColours = (kinds = []) => Object.fromEntries(kinds.filter(one => one.place)
  .toSorted((a, b) => a.place - b.place).map(one => [one.type, `var(--c${one.place})`]));

export const ENTITY_TYPES = entityColours(manifest.kinds);
export const typeName = type => String(type || 'other').replaceAll('_', ' ');

const SHAPES = {
  article: () => s('circle', { cx: 5, cy: 5, r: 4.5 }), proposition: () => s('circle', { cx: 5, cy: 5, r: 2.8 }),
  entity: () => s('path', { d: 'M5 0l5 5-5 5-5-5z' }), tag: () => s('rect', { x: .8, y: .8, width: 8.4, height: 8.4 }),
  robot: color => s('circle', { cx: 5, cy: 5, r: 3.5, style: `fill: none; stroke: ${color}`, 'stroke-width': 2 })
};
export const mark = (kind, color = KINDS[kind].color) => s('svg', { class: 'kind', viewBox: '0 0 10 10', style: `fill: ${color}`, 'aria-hidden': 'true' }, SHAPES[kind](color));

/** A button that opens the thing in the drawer. */
export const thing = (kind, id, label, color) =>
  h('button.thing', { type: 'button', onclick: () => select(kind, id) }, mark(kind, color), h('span', label));

// ── Words and numbers ──
export const day = iso => iso ? new Date(`${iso.slice(0, 10)}T12:00`).toLocaleDateString('en-US', { year: 'numeric', month: 'short', day: 'numeric' }) : '';

/** @param stays  milliseconds; longer for one with something to press */
export function toast(message, bad = false, stays = bad ? 9000 : 4000) {
  const made = h('div.toast' + (bad ? '.bad' : ''), message);
  document.getElementById('toasts').append(made);
  setTimeout(() => made.remove(), stays);
}

/** Shows a glow in el while promise is open; an error is written there with a way to try again. */
export async function loading(el, work, retry) {
  el.classList.add('loading');
  try { return await work; } catch (error) {
    if (error.name !== 'AbortError') el.replaceChildren(h('div.empty', { role: 'alert' }, h('p', error.message), retry && h('button.btn', { onclick: retry }, 'Try again')));
    throw error;
  } finally { el.classList.remove('loading'); }
}
