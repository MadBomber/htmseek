// Elements and words, for every page: also for the graph that was taken away (graph/alone.js), which has no collection
// and no server. ui.js gives them on.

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

// ── Words and numbers ──
export const count = number => Number(number).toLocaleString('en-US');
export const plural = (number, one, many = `${one}s`) => `${count(number)} ${Number(number) === 1 ? one : many}`;
export const capital = text => text ? text[0].toUpperCase() + text.slice(1) : '';
export const shorten = (text, max) => text.length > max ? text.slice(0, max - 1).trimEnd() + '…' : text;
