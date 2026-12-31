// The frame around a chart: its title, what it says, the table, and a menu.
//
// A chart is { name, title, about } and
//
//   empty(data), none(data)        whether there is nothing to draw, and what to say then
//   says(data)                     what it shows, as words and elements
//   extra(data, context)           what stands above the plot
//   spec({ data, width })          the Vega or Vega-Lite spec
//   click(datum, context)          a mark was chosen
//   events: { mousedown(datum, context), … }   other events of a mark
//   table(data, context)           { head, rows, note }. A cell is text, a number or an element:
//                                  what narrows is a button there, for those without a mouse
//
// context is what a view of a plugin is given: see components/extensions.js.
import { draw, resolved } from '../charts.js';
import { token } from '../tokens.js';
import { h, toast } from '../ui.js';

function save(name, href) {
  h('a', { href, download: name }).click();
}

async function picture(chart, name, type) {
  if (type === 'svg') {
    const url = URL.createObjectURL(new Blob([await chart.view.toSVG()], { type: 'image/svg+xml' }));
    save(`${name}.svg`, url);
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  } else {
    // Light ink needs its dark field; the SVG stays transparent
    const own = chart.view.background();
    try { save(`${name}.png`, await chart.view.background(token('field')).toImageURL('png', 2)); } finally { chart.view.background(own); }
  }
}

function showSpec(name, spec) {
  // What it draws comes first, then the rows
  const { datasets, data, ...rest } = resolved(spec), text = JSON.stringify({ ...rest, data, datasets }, null, 2);
  const dialog = h('dialog.spec', { 'aria-label': `Specification of ${name}`, onclose: () => dialog.remove() },
    h('header', h('h2', 'Vega specification'), h('button.btn', { type: 'button', onclick: () => navigator.clipboard.writeText(text).then(() => toast('Copied.'), () => toast('The browser did not allow copying.', true)) }, 'Copy'),
      h('button.btn', { type: 'button', onclick: () => dialog.close() }, 'Close')), h('pre.mono', { tabIndex: 0 }, text));
  document.body.append(dialog);
  dialog.showModal();
}

export function tableOf({ head, rows, note }, title) {
  const numeric = head.map((_name, i) => rows.length > 0 && rows.every(row => typeof row[i] === 'number' || row[i] === ''));
  const cell = (tag, value, i) => h(numeric[i] ? `${tag}.num` : tag, tag === 'th' ? { scope: 'col' } : {}, value instanceof Node ? value : String(value));
  return h('div.table', { tabIndex: 0, role: 'region', 'aria-label': `${title} as a table` }, h('table.data', h('thead', h('tr', head.map((name, i) => cell('th', name, i)))),
    h('tbody', rows.map(row => h('tr', row.map((value, i) => cell('td', value, i)))))), note && h('p.quiet', note));
}

const TOGGLE = Symbol('the Table button');
// what a button in a table stands for, whatever its number is now
const keyOf = one => (one.getAttribute('aria-label') ?? one.textContent).replace(/: [\d.,]+$/, '');
const unfocused = () => !document.activeElement || document.activeElement === document.body;

/** What the reader has made of the charts, to be given to those of new numbers: the tables, and where the focus was */
export function carried(figures) {
  const focus = figures.map(one => ({ name: one.chart.name, key: one.focusKey() })).find(one => one.key);
  return { tables: new Set(figures.filter(one => one.table).map(one => one.chart.name)), focus: focus ?? null };
}

export function restore(figures, { tables, focus }) {
  for (const figure of figures) {
    if (tables.has(figure.chart.name)) figure.flip();
    if (focus?.name === figure.chart.name) figure.refocus(focus.key);
  }
}

export class Figure {
  /** @param context a function that gives the context of now */
  constructor(chart, context) {
    this.chart = chart;
    this.context = context;
    this.says = h('p.says');
    this.extra = h('div.extra');
    this.el = h('div.plot');
    this.toggle = h('button.btn.bare', { type: 'button', 'aria-pressed': 'false', onclick: () => this.flip() }, 'Table');
    const act = work => async event => { event.currentTarget.closest('details').open = false; try { await work(); } catch (error) { toast(error.message, true); } };
    this.menu = h('details.menu', { onkeydown: event => { if (event.key === 'Escape' && this.menu.open) { event.stopPropagation(); this.menu.open = false; this.menu.firstChild.focus(); } } },
      h('summary.btn.bare', { 'aria-label': `Save “${chart.title}”` }, 'Save'), h('div',
        h('button', { type: 'button', onclick: act(() => picture(this.live, `htmseek-${chart.name}`, 'svg')) }, 'Save as SVG'),
        h('button', { type: 'button', onclick: act(() => picture(this.live, `htmseek-${chart.name}`, 'png')) }, 'Save as PNG'),
        h('button', { type: 'button', onclick: act(() => showSpec(chart.title, this.spec)) }, 'Show the Vega spec')));
    this.root = h('section.figure', { 'data-chart': chart.name, 'aria-label': chart.title },
      h('header', h('h3', chart.title), h('div.tools', this.toggle, this.menu), this.says),
      this.extra, this.el, chart.about && h('p.about', chart.about));
    this.width = 0;
  }

  /** New numbers: writes the words now; the caller draws. */
  fill(data) {
    const { chart } = this;
    this.data = data;
    this.gone = chart.empty(data);
    this.root.classList.remove('waiting');
    this.root.classList.toggle('without', this.gone);
    this.says.replaceChildren(...[this.gone ? chart.none?.(data) ?? 'There is nothing to draw here.' : chart.says?.(data)].flat().filter(Boolean));
    this.extra.replaceChildren(...[!this.gone && chart.extra?.(data, this.context())].filter(Boolean));
    // the table of the last numbers must not stay to be clicked: with nothing to draw it goes
    if (this.table && this.gone) {
      this.table.remove();
      this.table = null;
      this.root.classList.remove('as-table');
      this.toggle.setAttribute('aria-pressed', 'false');
    } else if (this.table) this.show();
  }

  show() {
    this.table?.remove();
    this.table = tableOf(this.chart.table(this.data, this.context()), this.chart.title);
    this.el.after(this.table);
  }

  flip() {
    if (!this.data || this.gone) return;
    const on = !this.table;
    if (on) this.show(); else { this.table.remove(); this.table = null; }
    this.root.classList.toggle('as-table', on);
    this.toggle.setAttribute('aria-pressed', String(on));
    if (!on) this.draw();
  }

  /** @return what has the focus in here, or null */
  focusKey() {
    const active = document.activeElement;
    if (!active || !this.root.contains(active)) return null;
    return active === this.toggle ? TOGGLE : keyOf(active);
  }

  /** The same button of the table again, or the Table button, unless the reader is elsewhere by now */
  refocus(key) {
    // what is inert takes no focus: the tab says when it lets go of a chart of a plugin
    const held = this.root.closest?.('[inert]');
    if (held) return held.addEventListener('released', () => this.refocus(key), { once: true });
    if (!unfocused()) return undefined;
    const same = key !== TOGGLE && this.table && [...this.table.querySelectorAll('button')].find(one => keyOf(one) === key);
    return (same || this.toggle).focus({ preventScroll: true });
  }

  async draw() {
    if (!this.data || this.table || this.left) return;
    const turn = this.turn = (this.turn || 0) + 1;
    if (this.gone) { this.stop(); this.el.replaceChildren(); return; }
    const { chart, data } = this, width = this.width = Math.floor(this.el.clientWidth);
    if (width < 80) return;
    this.el.style.minHeight = `${this.el.offsetHeight}px`; // so that the page does not jump
    this.stop();
    const spec = this.spec = chart.spec({ data, width });
    const tell = handler => datum => handler(datum, this.context());
    const live = await draw(this.el, spec, {
      click: chart.click && tell(chart.click),
      on: Object.fromEntries(Object.entries(chart.events ?? {}).map(([name, handler]) => [name, tell(handler)]))
    });
    this.el.style.minHeight = '';
    if (turn !== this.turn || this.left) { live.stop(); return; }
    this.live = live;
  }

  /** Draws again when the frame has another width */
  refit() {
    if (this.width && this.el.clientWidth && Math.abs(this.el.clientWidth - this.width) > 2) return this.draw();
    return undefined;
  }

  stop() { if (this.live) { this.live.stop(); this.live = null; } }
  leave() { this.left = true; this.stop(); }
}
