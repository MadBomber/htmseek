// Graph: the documents of the search, what two or more of them have, and what one of them leads to, as a picture in
// three dimensions (graph/picture.js) and, below it, in words. A click on what is shared narrows the search, one on a
// document opens it. How many documents are drawn the reader chooses (graph/size.js); of a larger search they are the first,
// and filters are offered that leave few enough to draw them all.
import { manifest, scoped } from '../../api.js';
import { buildModel } from '../../graph/model.js';
import { keepingFocus } from '../../focus.js';
import { Picture } from '../../graph/picture.js';
import { asked, chooser, keep } from '../../graph/size.js';
import { capital, count, h, plural, s } from '../../ui.js';
import { tipped } from '../../tips.js';

const DOCUMENTS = manifest.wording?.documents || 'documents';

let tab = null;

export function mount(element, { signal, state }) {
  tab = new Tab(element, state, signal);
  tab.styled = styled();
  // Nobody sees a layout of a page that is not looked at
  document.addEventListener('visibilitychange', () => tab?.seen(document.visibilityState !== 'hidden'), { signal: tab.listening.signal });
}

/** Once the style of the tab is there, or cannot be had. A picture without it has no height of its own, and grows with its canvas */
export function styled() {
  let link = document.getElementById('style-graph');
  if (link?.sheet) return Promise.resolve();
  if (!link) document.head.append(link = h('link', { id: 'style-graph', rel: 'stylesheet', href: '/css/graph.css' }));
  return new Promise(done => {
    link.addEventListener('load', done);
    link.addEventListener('error', () => { link.remove(); done(); }); // the next time it is asked for again
  });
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
    this.styled = null; // the promise of the style, see styled()
    this.answer = null; // of api/results, that the picture is of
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
    this.answer = answer;
    this.picture?.halt();
    this.element.setAttribute('aria-busy', 'true');
    this.status.textContent = 'Drawing…';
    if (!answer || answer.query !== query.toString()) return;
    try {
      const drawing = await this.state.ask(sized('/api/drawing'), query, { signal: this.signal });
      await this.styled;
      if (mine === this.turn) this.show(drawing);
    } catch (error) {
      if (error.name !== 'AbortError' && mine === this.turn) this.fail(error, answer);
    }
  }

  show(drawing) {
    keepingFocus([this.body], () => this.put(drawing));
  }

  put(drawing) {
    this.element.removeAttribute('aria-busy');
    this.status.textContent = '';
    const key = JSON.stringify(drawing);
    if (key === this.drawn) { this.picture?.run(); return; }
    this.clear();
    this.drawn = key;
    if (!drawing.total) this.body.replaceChildren(h('div.empty', h('h2', 'Nothing to draw'), h('p', 'Nothing matches all of that. Take something away above.')));
    else this.draw(drawing);
  }

  /** Once until the answer is there: a filter that is asked for again is taken away, and what
   *  is still on the page is of the search before */
  narrow(filter) {
    if (this.asked || this.element.hasAttribute('aria-busy')) return;
    this.asked = true;
    this.state.narrow(filter);
  }

  /** Draws the same search in another size, which this browser keeps */
  resize(change) {
    keep(change);
    return this.update({ answer: this.answer });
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
      this.undrawn(error, drawing, act);
      return;
    }
    this.picture = picture;
    this.body.replaceChildren(...this.about(drawing), h('div.frame', picture.element, controls(picture)), h('p.quiet.hint', HINT), ...lists(drawing, act),
      download(this.state.now().query));
    // the library comes from the server, and the browser may have no WebGL: the lists are there already
    Promise.resolve(picture.start()).catch(error => { if (picture === this.picture) this.undrawn(error, drawing, act); });
  }

  /** What stands above the picture: how much of the search it is */
  about(drawing) { return [chooser(drawing, DOCUMENTS, change => this.resize(change))].filter(Boolean); }

  /** Without a picture the lists say it alone */
  undrawn(error, drawing, act) {
    console.error(error);
    this.picture?.destroy();
    this.picture = null;
    this.body.replaceChildren(...this.about(drawing), h('p.said', { role: 'alert' }, error.message), ...lists(drawing, act));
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

/** The way to take the graph along, which says what one gets: the browser saves the file and shows nothing else */
export const download = query => h('div.download', h('a.btn', { href: exportOf(query), download: '' }, arrow(), 'Download this graph'),
  h('p.quiet', 'You get an interactive web page in one file. Open it in any browser, print it, keep it, or email it to collaborators. They do not need HTMseek.'));

// An arrow into a tray
const arrow = () => s('svg', { viewBox: '0 0 24 24', 'aria-hidden': 'true' }, s('path', { d: 'M12 3v12' }), s('path', { d: 'M7 10.5l5 5 5-5' }), s('path', { d: 'M4 16v4h16v-4' }));

/** Where the page to take away is: of this search, as the picture is */
export const exportOf = query => { const search = query.toString(), path = sized('/export/graph.html'); return scoped(search ? `${path}${path.includes('?') ? '&' : '?'}${search}` : path); };

/** An address with the size that the reader chose, if any */
const sized = path => asked() ? `${path}?${asked()}` : path;

/** What leads to a picture of all that is found, when this one is of the first of them only; null when nothing does */
export function narrower({ limit, suggestions = [] }, narrow) {
  if (!suggestions.length) return null;
  return h('section.narrower-by', h('h3', 'To draw all of a search, narrow it'), suggestions.some(one => one.count > limit) &&
    h('p.quiet', `None of these leaves ${count(limit)} or fewer by itself. Choose one, then narrow again; the number beside each is what stays.`),
  h('p.further', suggestions.map(one => h('button.sug', { type: 'button', onclick: () => narrow(one.filter) }, `${one.of}: ${one.text}`, h('span.num', count(one.count))))));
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
export function lists({ documents, shared, left_out, links = [], links_left_out = 0, total = documents.length, limit, suggestions }, { narrow, open }) {
  const joined = links.length > 0, some = total > documents.length;
  return [
    h('p.legend', h('span', swatch('document', 'document'), capital(DOCUMENTS)), groups(shared).map(one => h('span', swatch(one.kind, one.token), one.label)),
      joined && h('span', h('i.swatch.link', { 'aria-hidden': 'true' }, '→'), 'Leads to')),
    shared.length ? h('section.shared', h('h3', `Shared by these ${DOCUMENTS}`),
      some && h('p.quiet', `The numbers count the ${count(documents.length)} that are drawn. To narrow by one finds it in the others too.`), groups(shared).map(one => h('p.further', h('b', one.label),
      one.things.map(thing => tipped(h('button.sug', { type: 'button', onclick: () => narrow(thing.filter) }, thing.text, h('span.num', count(thing.documents.length))), 'Narrow by it', { standing: true })))),
      left_out > 0 && h('p.quiet', `${plural(left_out, 'more thing')} that fewer of them share ${left_out === 1 ? 'is' : 'are'} not drawn.`))
      : h('p.quiet', documents.length > 1 ? `These ${DOCUMENTS} share nothing${joined ? '. Links join them.' : ' that could join them.'}` : 'One alone shares nothing.'),
    joined && linked(documents, links, links_left_out, open),
    narrower({ limit, suggestions }, narrow),
    h('details.drawn', h('summary', `The ${count(documents.length)} drawn`),
      h('ol', documents.map(one => h('li', h('button.btn.bare', { type: 'button', onclick: () => open(one.id) }, one.title)))))
  ].filter(Boolean);
}

const FEW = 12; // links that are listed without being asked for

/** The links in words: from which document to which, and of what kind. The kind is what a source wrote: it is text here */
export function linked(documents, links, left_out, open) {
  const titles = new Map(documents.map(one => [one.id, one.title]));
  const end = id => h('button.btn.bare', { type: 'button', onclick: () => open(id) }, titles.get(id));
  const known = links.filter(one => titles.has(one.from) && titles.has(one.to));
  return h('details.linked', { open: known.length <= FEW }, h('summary', `${plural(known.length, 'link')} between these ${DOCUMENTS}`),
    h('ol', known.map(one => h('li', end(one.from), h('span.to', { 'aria-label': 'leads to' }, ' → '), end(one.to), one.kind && h('small.kind', one.kind)))),
    left_out > 0 && h('p.quiet', `${plural(left_out, 'more link')} between them ${left_out === 1 ? 'is' : 'are'} not drawn.`));
}

// How the picture is moved with a mouse or a finger. The buttons in it do the same for the keyboard
const HINT = 'Drag to turn it. Drag with the right button, or with Shift held, to move it. Pinch, or scroll with Ctrl or ⌘ held, to zoom. A finger turns it sideways, and scrolls the page up and down.';

function controls(picture) {
  const button = (text, label, act) => tipped(h('button.btn', { type: 'button', 'aria-label': label, onclick: act }, text), label);
  return h('div.zoom', button('↺', 'Turn left', () => picture.turn(-1)), button('↻', 'Turn right', () => picture.turn(1)),
    button('+', 'Closer', () => picture.zoom(1.3)), button('−', 'Farther', () => picture.zoom(1 / 1.3)), button('Fit', 'All of it', () => picture.refit()));
}
