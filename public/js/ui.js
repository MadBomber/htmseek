// Small parts the views are made of.
import { manifest } from './api.js';
import { select } from './bus.js';

/** h('button.btn.primary', { onclick, disabled, 'aria-label': … }, 'Text', node, [nodes]) */
export function h(what, props, ...children) {
  const [tag, ...classes] = what.split('.');
  const made = document.createElement(tag || 'div');
  if (classes.length) made.className = classes.join(' ');
  if (props && (typeof props !== 'object' || props instanceof Node || Array.isArray(props))) { children.unshift(props); props = null; }
  for (const [name, value] of Object.entries(props || {})) {
    if (value == null || value === false) continue;
    if (name.startsWith('on')) made.addEventListener(name.slice(2), value);
    else if (name === 'style' && typeof value === 'object') for (const [rule, set] of Object.entries(value)) made.style.setProperty(rule, set);
    else if (name in made && !name.includes('-') && name !== 'list') made[name] = value;
    else made.setAttribute(name, value === true ? '' : value);
  }
  made.append(...children.flat(Infinity).filter(child => child != null && child !== false));
  return made;
}

/** SVG elements: s('circle', { cx: 5, cy: 5, r: 2 }) */
export function s(tag, attributes = {}, ...children) {
  const made = document.createElementNS('http://www.w3.org/2000/svg', tag);
  for (const [name, value] of Object.entries(attributes)) {
    if (value == null || value === false) continue;
    if (name.startsWith('on')) made.addEventListener(name.slice(2), value); else made.setAttribute(name, value);
  }
  made.append(...children.flat(Infinity).filter(child => child != null && child !== false));
  return made;
}

// ── Kinds: the same colour and shape everywhere ──
// A colour is var(--name), which follows the theme by itself. What draws on a
// canvas asks token() for the name in `token`.
const kind = (one, many, token) => ({ one, many, token, color: `var(--${token})` });
export const KINDS = {
  article: kind('Article', 'Articles', 'document'),
  proposition: kind('Proposition', 'Propositions', 'proposition'),
  entity: kind('Entity', 'Entities', 'entity'),
  tag: kind('Tag', 'Tags', 'tag'),
  topic: kind('Topic', 'Topics', 'ink'),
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
  topic: () => s('rect', { x: 2.5, y: 0, width: 5, height: 10, rx: 2.5 }),
  robot: color => s('circle', { cx: 5, cy: 5, r: 3.5, style: `fill: none; stroke: ${color}`, 'stroke-width': 2 })
};
export const mark = (kind, color = KINDS[kind].color) => s('svg', { class: 'kind', viewBox: '0 0 10 10', style: `fill: ${color}`, 'aria-hidden': 'true' }, SHAPES[kind](color));

/** A button that opens the thing in the drawer. */
export const thing = (kind, id, label, color) =>
  h('button.thing', { type: 'button', onclick: () => select(kind, id) }, mark(kind, color), h('span', label));

// ── Words and numbers ──
export const count = number => Number(number).toLocaleString('en-US');
export const plural = (number, one, many = `${one}s`) => `${count(number)} ${Number(number) === 1 ? one : many}`;
export const capital = text => text ? text[0].toUpperCase() + text.slice(1) : '';
export const shorten = (text, max) => text.length > max ? text.slice(0, max - 1).trimEnd() + '…' : text;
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

/** segmented({ all: 'All', mesh: 'MeSH' }, 'all', key => …) */
export function segmented(choices, chosen, change, label) {
  const group = h('div.segmented', { role: 'group', 'aria-label': label });
  for (const [key, text] of Object.entries(choices)) {
    group.append(h('button', { type: 'button', 'aria-pressed': String(key === chosen), onclick: event => {
      for (const button of group.children) button.setAttribute('aria-pressed', String(button === event.currentTarget));
      change(key);
    } }, text));
  }
  return group;
}
