// A text that its source wrote in Markdown (SourceInfo#format), as elements to read. Every letter of the
// text is put in as text: no HTML of it is read by the browser. The only address a text can bring
// is that of a link to the web (see ../markdown.js). The names that the server found are where they were.
import { h } from '../ui.js';
import { blocks, lines } from '../markdown.js';
import { marked } from './parts.js';

/** Where the names are in a text that was cut at them: [{ from, to, id }], and the text whole */
export function named(pieces) {
  const names = [];
  let at = 0;
  for (const [text, id] of pieces) {
    if (id != null) names.push({ from: at, to: at + text.length, id });
    at += text.length;
  }
  return { text: pieces.map(([text]) => text).join(''), names };
}

/** A part of the text, cut at the names in it: [[text], [text, id], …] as the server sends a text */
export function cut({ text, at }, names) {
  const made = [], end = at + text.length;
  let from = at;
  for (const name of names) {
    if (name.to <= from || name.from >= end) continue;
    if (name.from > from) made.push([text.slice(from - at, name.from - at)]);
    made.push([text.slice(Math.max(name.from, from) - at, Math.min(name.to, end) - at), name.id]);
    from = Math.min(name.to, end);
  }
  if (from < end) made.push([text.slice(from - at)]);
  return made;
}

const HEADINGS = ['h4', 'h4', 'h5', 'h6', 'h6', 'h6']; // below the headings of the drawer

/** @param pieces the text as the server sends it: [[text], [text, entity id], …]
 *  @param types  Map of entity id => type, for the colour of a name
 *  @return the elements of the text */
export function written(pieces, types) {
  const { text, names } = named(pieces);
  // inside a link and inside code a name is not a button
  const span = (one, quiet = false) => {
    if (one.text != null) return quiet ? one.text : marked(cut(one, names), types);
    const children = one.children.map(child => span(child, quiet || one.tag === 'a' || one.tag === 'code'));
    return one.tag === 'a' ? h('a', { href: one.href, target: '_blank', rel: 'noopener noreferrer nofollow' }, children) : h(one.tag, children);
  };
  const block = one => ({
    heading: () => h(HEADINGS[one.level - 1], one.spans.map(each => span(each))),
    paragraph: () => h('p', one.spans.map(each => span(each))),
    list: () => h(one.ordered ? 'ol' : 'ul', { start: one.ordered && one.start }, one.items.map(item => h('li', item.map(each => span(each))))),
    quote: () => h('blockquote', one.blocks.map(block)),
    code: () => h('pre', h('code', one.text)),
    rule: () => h('hr')
  })[one.type]();
  return blocks(lines(text)).map(block);
}
