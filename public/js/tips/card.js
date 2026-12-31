// What a tooltip says, as elements: one line, or a small card with the kind of thing, its name, lines about it and
// what a click does. Everything is written as text, so a title from somewhere else cannot bring markup with it.

const made = (name, text) => Object.assign(document.createElement(name.split('.')[0]), { className: name.split('.')[1] ?? '', textContent: text });

/** A line may be a text, or [name, value]: the name at the left and the value, which stands out, at the right */
function line(one) {
  if (!Array.isArray(one)) return made('div.tt-line', String(one));
  const row = made('div.tt-pair', '');
  row.append(made('span', String(one[0])), ' ', made('b', String(one[1])));
  return row;
}

/** @param what  a text; or { kind, title, lines, act }, each of which may be missing; or a function that gives nodes
 *  @returns [Node] */
export function card(what) {
  if (typeof what === 'function') return [what()].flat(Infinity).filter(Boolean);
  if (typeof what === 'string') return what ? [made('span.tt-text', what)] : [];
  const { kind, title, lines = [], act } = what ?? {};
  const plain = !kind && !act && !lines.length;
  return [kind && made('span.tt-kind', kind), title && made(plain ? 'span.tt-text' : 'strong.tt-title', title), ...lines.map(line), act && made('div.tt-act', act)].filter(Boolean);
}

/** What a tooltip adds to the name of its thing, as one text for who does not see it: the kind, the lines and what a
 *  click does. The title is left out: it is what the thing itself says. Nothing for what a function draws.
 *  @returns String */
export function words(what) {
  if (typeof what === 'string') return what;
  if (typeof what === 'function' || !what) return '';
  const { kind, lines = [], act } = what;
  return [kind, ...lines.map(one => Array.isArray(one) ? one.join(' ') : String(one)), act].filter(Boolean).join('. ');
}
