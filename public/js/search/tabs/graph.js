// Graph: the documents of the search and what two or more of them have. A click on
// what is shared narrows the search, one on a document opens it. Above the limit
// there is no picture, but filters that lead to one.
import { manifest, scoped } from '../../api.js';
import { buildModel } from '../../graph/model.js';
import { Picture } from '../../graph/picture.js';
import { capital, count, h, plural } from '../../ui.js';

const DOCUMENTS = manifest.wording?.documents || 'documents';

let tab = null;

export function mount(element, { signal, state }) {
  if (!document.getElementById('style-graph')) document.head.append(h('link', { id: 'style-graph', rel: 'stylesheet', href: '/css/graph.css' }));
  tab = new Tab(element, state, signal);
  // Nobody sees a layout of a page that is not looked at
  document.addEventListener('visibilitychange', () => tab?.seen(document.visibilityState !== 'hidden'), { signal: tab.listening.signal });
}

export function update(given) { tab?.update(given); }

export function unmount() {
  tab?.leave();
  tab = null;
}

export class Tab {
  /** make(model, act): the picture of a drawing, a test seam */
  constructor(element, state, signal, make = (model, act) => new Picture(model, act)) {
    Object.assign(this, { element, state, signal, make });
    this.listening = new AbortController();
    this.turn = 0;      // only the answer to the last question is drawn
    this.picture = null;
    this.drawn = null;  // what the picture is of
    this.asked = false; // whether a filter was asked for that the page does not show yet
    this.status = h('p.quiet.status', { role: 'status' });
    this.body = h('div.body');
    element.append(this.status, this.body);
  }

  /** answer: of api/results; null while it is on its way. One of the words alone, on the way to
   *  one by meaning, is not yet that of this search */
  async update({ answer }) {
    const mine = ++this.turn, { query } = this.state.now();
    this.asked = false;
    this.picture?.halt();
    this.element.setAttribute('aria-busy', 'true');
    this.status.textContent = 'Drawing…';
    if (!answer || answer.query !== query.toString()) return;
    try {
      const drawing = await this.state.ask('/api/drawing', query, { signal: this.signal });
      if (mine === this.turn) this.show(drawing);
    } catch (error) {
      if (error.name !== 'AbortError' && mine === this.turn) this.fail(error, answer);
    }
  }

  show(drawing) {
    this.element.removeAttribute('aria-busy');
    this.status.textContent = '';
    const key = JSON.stringify(drawing);
    if (key === this.drawn) { this.picture?.run(); return; }
    this.clear();
    this.drawn = key;
    if (drawing.too_many) this.body.replaceChildren(tooMany(drawing, filter => this.narrow(filter)));
    else if (!drawing.total) this.body.replaceChildren(h('div.empty', h('h2', 'Nothing to draw'), h('p', 'Nothing matches all of that. Take something away above.')));
    else this.draw(drawing);
  }

  /** Once until the answer is there: a filter that is asked for again is taken away, and what
   *  is still on the page is of the search before */
  narrow(filter) {
    if (this.asked || this.element.hasAttribute('aria-busy')) return;
    this.asked = true;
    this.state.narrow(filter);
  }

  draw(drawing) {
    const act = {
      narrow: filter => this.narrow(filter),
      // another document while one is open is no step of its own
      open: id => this.state.go({ open: id }, { replace: this.state.now().open !== null })
    };
    let picture;
    try {
      picture = this.make(buildModel(drawing), act);
    } catch (error) {
      console.error(error);
      this.body.replaceChildren(h('p.said', { role: 'alert' }, error.message), ...lists(drawing, act));
      return;
    }
    this.picture = picture;
    this.body.replaceChildren(h('div.frame', picture.element, controls(picture)), ...lists(drawing, act),
      h('p.save', h('a', { href: scoped('/export/graph.html'), download: '' }, `Save the graph of the whole collection as a page of its own`)));
    picture.start();
  }

  seen(visible) {
    if (visible) { if (!this.element.hasAttribute('aria-busy')) this.picture?.run(); } else this.picture?.halt();
  }

  fail(error, answer) {
    this.element.removeAttribute('aria-busy');
    this.status.textContent = '';
    this.clear();
    this.body.replaceChildren(h('div.empty', { role: 'alert' }, h('p', error.message), h('button.btn', { type: 'button', onclick: () => this.update({ answer }) }, 'Try again')));
  }

  clear() {
    this.picture?.destroy();
    this.picture = this.drawn = null;
    this.body.replaceChildren();
  }

  leave() {
    this.turn++;
    this.listening.abort();
    this.clear();
  }
}

/** Why there is no picture, and what leads to one */
export function tooMany({ total, limit, exact, suggestions }, narrow) {
  const said = total > limit
    ? `There are ${exact ? '' : 'more than '}${count(total)} ${DOCUMENTS}. A graph is drawn for ${count(limit)} or fewer.`
    : `Not all ${DOCUMENTS} of this search can be listed, so they are not drawn. Narrow it further.`;
  return h('div.empty.too-many', h('h2', 'Too many to draw'), h('p', said),
suggestions.length ? [h('p', suggestions.some(one => one.count > limit)
    ? `None of these leaves ${count(limit)} or fewer by itself. Choose one, then narrow again; the number beside each is what stays.`
    : 'Narrow the search, for example by one of these:'),
      h('p.further', suggestions.map(one => h('button.sug', { type: 'button', title: one.of, onclick: () => narrow(one.filter) }, `${one.of}: ${one.text}`, h('span.num', count(one.count)))))]
      : h('p', 'Narrow the search with the counts beside it, or with more words.'));
}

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

/** The picture in words: what each sign stands for, what is shared and the documents. All can be reached by keyboard */
export function lists({ documents, shared, left_out }, { narrow, open }) {
  return [
    h('p.legend', h('span', swatch('document', 'document'), capital(DOCUMENTS)), groups(shared).map(one => h('span', swatch(one.kind, one.token), one.label))),
    shared.length ? h('section.shared', h('h3', `Shared by these ${DOCUMENTS}`), groups(shared).map(one => h('p.further', h('b', one.label),
      one.things.map(thing => h('button.sug', { type: 'button', title: 'Narrow by it', onclick: () => narrow(thing.filter) }, thing.text, h('span.num', count(thing.documents.length)))))),
      left_out > 0 && h('p.quiet', `${plural(left_out, 'more thing')} that fewer of them share ${left_out === 1 ? 'is' : 'are'} not drawn.`))
      : h('p.quiet', documents.length > 1 ? `These ${DOCUMENTS} share nothing that could join them.` : 'One alone shares nothing.'),
    h('details.drawn', h('summary', `The ${count(documents.length)} drawn`),
      h('ol', documents.map(one => h('li', h('button.btn.bare', { type: 'button', onclick: () => open(one.id) }, one.title)))))
  ].filter(Boolean);
}

function controls(picture) {
  const button = (text, label, act) => h('button.btn', { type: 'button', 'aria-label': label, title: label, onclick: act }, text);
  return h('div.zoom', button('+', 'Closer', () => picture.zoom(1.3)), button('−', 'Farther', () => picture.zoom(1 / 1.3)), button('Fit', 'All of it', () => picture.refit()));
}
