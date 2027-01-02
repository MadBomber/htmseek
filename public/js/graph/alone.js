// The page that was taken away: the picture of the Graph tab, in a file of its own that asks no server for anything
// (Htmseek::Export puts it together). It opens as whoever made it had turned the picture, and comes back to that. What is
// pointed at cannot narrow a search here, so a click shows what the file knows about it.
import { capital, count, h, plural } from '../elements.js';
import { pointOf } from './asked.js';
import { legend, groups } from './legend.js';
import { Hidden } from './hidden.js';
import { buildModel } from './model.js';
import { Picture } from './picture.js';
import { drawSheet } from './sheet.js';

const read = id => JSON.parse(document.getElementById(id).textContent);
const button = (text, act, label) => h('button', { type: 'button', onclick: act, 'aria-label': label ?? null }, text);

/** What the file is of: "5 of 41 documents. Searched for: “leukemia”, 2006" */
export function about({ documents, total, exact, wording }, searched = [], hidden = []) {
  const drawn = documents.length, all = exact && total <= drawn;
  return [`${all ? count(drawn) : `${count(drawn)} of ${exact ? '' : 'more than '}${count(total)}`} ${wording}.`, searched.length && `Searched for: ${searched.join(', ')}.`, hidden.length && `Hidden by who sent it: ${hidden.join(', ')}.`].filter(Boolean).join(' ');
}

/** How the picture stood, when it is one of this drawing */
export const fitting = (standing, points) => standing?.places?.length === points && standing.places.flat().every(Number.isFinite) ? standing : null;

/** What is known about a document, as elements. open, thing: show another document, and what is shared */
export function documentCard(one, data, open, thing) {
  const { text, url, facts = [] } = data.details[one.id] ?? {}, titles = new Map(data.documents.map(each => [each.id, each.title]));
  const shared = data.shared.filter(each => each.documents.includes(one.id));
  const ends = (from, to) => [...new Set(data.links.filter(each => each[from] === one.id && titles.has(each[to])).map(each => each[to]))];
  const list = (title, ids) => ids.length > 0 && [h('h3', title), h('ul', ids.map(id => h('li', button(titles.get(id), () => open(id)))))];
  return [
    h('h2', { tabIndex: -1 }, one.title), one.date && h('p.quiet', one.date),
    /^https?:\/\//.test(url ?? '') && h('p', h('a', { href: url, target: '_blank', rel: 'noopener noreferrer' }, 'Open where it is from')),
    facts.length > 0 && h('dl', facts.map(([name, value]) => [h('dt', name), h('dd', value)])),
    text && h('p.text', text),
    shared.length > 0 && [h('h3', 'It shares'), h('ul', shared.map(each => h('li', button(`${each.label}: ${each.text}`, () => thing(each.filter)))))],
    list('It leads to', ends('from', 'to')), list('To it leads', ends('to', 'from'))
  ].flat().filter(Boolean);
}

/** What is shared, and the documents that have it */
export function sharedCard(one, data, open) {
  const have = data.documents.filter(each => one.documents.includes(each.id));
  return [h('h2', { tabIndex: -1 }, one.text), h('p.quiet', `${one.label}. ${capital(data.wording)} that have it: ${count(have.length)}`), h('ul', have.map(each => h('li', button(each.title, () => open(each.id)))))];
}

class Page {
  constructor(all, kept) {
    const hidden = Hidden.read(kept?.hidden), data = hidden.of(all);
    this.gone = hidden.names(all);
    this.asked = kept?.asked === true ? pointOf(kept.searched ?? [], data, data.wording, false) : null;
    const model = buildModel({ ...data, asked: this.asked }), base = fitting(kept?.standing, model.N);
    Object.assign(this, { data, kept });
    this.picture = new Picture(model, { open: id => this.open(id), narrow: filter => this.thing(filter), says: i => i < model.documents ? 'Click to read it' : 'Click to see what has it' },
      { base, scrolls: matchMedia('(max-width: 800px)').matches });
    this.card = h('section.card', { hidden: true });
    this.lists = h('section', this.contents());
    this.paper = h('canvas');
  }

  contents() {
    const { documents, shared, wording, links } = this.data;
    return [h('h2', `The ${plural(documents.length, 'document', wording)}`), h('ul', documents.map(one => h('li', button(one.title, () => this.open(one.id))))),
      shared.length > 0 && [h('h2', 'What they share'), groups(shared).map(group => [h('h3', group.label), h('ul', group.things.map(one => h('li', button(`${one.text} (${count(one.documents.length)})`, () => this.thing(one.filter)))))])],
      h('h2', 'What the signs mean'), legend(shared, wording, links.length > 0, this.sign()),
      h('h2', 'How to move the graph'), h('p.quiet', 'Drag to turn it. Drag with the right button, or with Shift held, to move it. Scroll or pinch to zoom. Home brings back the view it was sent with.')].flat(3).filter(Boolean);
  }

  // What the ball with the question mark is called, when it is there
  sign() { return this.asked && 'What was searched for'; }

  show() {
    const { data, kept, picture } = this, said = about(data, kept?.searched, this.gone);
    document.title = data.title;
    const controls = h('div.controls', button('Home', () => picture.home(), 'Home: the view it was sent with'), button('Fit', () => picture.refit(), 'Fit: all of it'), button('↺', () => picture.turn(-1), 'Turn left'), button('↻', () => picture.turn(1), 'Turn right'),
      button('+', () => picture.zoom(1.3), 'Closer'), button('−', () => picture.zoom(1 / 1.3), 'Farther'), button('Print', () => print()));
    document.getElementById('page').append(h('div.frame', picture.element, controls), h('aside', h('h1', data.title), h('p.quiet', said), this.card, this.lists));
    document.getElementById('paper').append(h('h1', data.title), h('p', said), this.paper, legend(data.shared, data.wording, data.links.length > 0, this.sign()),
      h('ol', data.documents.map(one => h('li', one.title, one.date && ` (${one.date})`, data.details[one.id]?.url && h('small', ` ${data.details[one.id].url}`)))));
    addEventListener('beforeprint', () => this.print());
    picture.start().catch(error => { console.error(error); picture.element.replaceChildren(h('p.said', { role: 'alert' }, 'The picture cannot be drawn here: it needs WebGL. The lists say the same.')); });
  }

  open(id) { this.put(documentCard(this.data.documents.find(one => one.id === id), this.data, next => this.open(next), filter => this.thing(filter))); }

  thing(filter) { this.put(sharedCard(this.data.shared.find(one => one.filter === filter), this.data, id => this.open(id))); }

  put(parts) {
    this.card.replaceChildren(button('Back to the lists', () => this.close()), ...parts);
    this.card.hidden = false;
    this.lists.hidden = true;
    this.card.querySelector('h2').focus({ preventScroll: true });
    this.card.parentElement.scrollTop = 0;
    if (this.picture.make.scrolls) this.card.scrollIntoView();
  }

  close() {
    this.card.hidden = true;
    this.lists.hidden = false;
    this.lists.querySelector('button')?.focus({ preventScroll: true });
  }

  print() {
    const colours = getComputedStyle(document.getElementById('paper'));
    if (this.picture.graph) drawSheet(this.picture, this.paper, name => colours.getPropertyValue(`--${name}`).trim());
  }
}

if (globalThis.document?.getElementById('drawing')) {
  const kept = read('kept');
  if (/^[a-z][a-z0-9-]*$/.test(kept?.theme ?? '')) document.documentElement.dataset.theme = kept.theme;
  new Page(read('drawing'), kept).show();
}
