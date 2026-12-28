// A chart of a plugin, in the frame that the core's own charts have. The script
// of a view for the slot "observatory" is then:
//
//   import { asView } from '/js/observatory/extension.js';
//   const view = asView(chart, '/api/x/shelf/rooms');
//   export const mount = view.mount;
//   export const update = view.update;
//   export const unmount = view.unmount;
//
// chart is what observatory/figure.js says of one; its data is what the address
// answers to the present query, or what chart.read makes of that. A click on a
// mark narrows: context.narrow(filter).
import { Figure } from './figure.js';

export function asView(chart, address, make = (of, context) => new Figure(of, context)) {
  const shown = new Map(); // element => what is known of it

  async function load(element, context) {
    const one = shown.get(element);
    if (!one) return;
    one.context = context;
    const key = context.query.fingerprint();
    if (key === one.key) return;
    one.key = key;
    const turn = ++one.turn;
    // as the core's own: faded, and not to be chosen until it is drawn anew
    one.focus ??= one.figure.focusKey();
    one.figure.root.classList.add('waiting');
    one.figure.root.inert = true;
    try {
      const answer = await context.ask(address);
      if (turn !== one.turn || !shown.has(element)) return;
      one.figure.fill(chart.read ? chart.read(answer) : answer);
      await one.figure.draw();
      if (turn !== one.turn) return;
      release(one);
    } catch (error) {
      if (turn === one.turn) { one.key = null; release(one); } // the next change tries again
      throw error;
    }
  }

  function release(one) {
    one.figure.root.inert = false;
    if (one.focus && (!document.activeElement || document.activeElement === document.body)) one.figure.refocus(one.focus);
    one.focus = null;
  }

  function mount(element, context) {
    const one = { context, key: null, turn: 0 };
    one.figure = make(chart, () => one.context);
    one.figure.root.classList.add('waiting');
    element.replaceChildren(one.figure.root);
    let wait = 0;
    const watcher = new ResizeObserver(() => { clearTimeout(wait); wait = setTimeout(() => one.figure.refit(), 120); });
    watcher.observe(element);
    one.stop = () => { watcher.disconnect(); clearTimeout(wait); one.figure.leave(); };
    shown.set(element, one);
    return load(element, context);
  }

  function unmount(element) {
    shown.get(element)?.stop();
    shown.delete(element);
  }

  return { mount, update: load, unmount };
}
