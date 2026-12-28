// A chart of a plugin, in the frame that the core's own charts have. The script
// of a view for the slot "observatory" is then:
//
//   import { asView } from '/js/observatory/extension.js';
//   const view = asView(chart, '/api/x/shelf/rooms');
//   export const mount = view.mount;
//   export const unmount = view.unmount;
//
// chart is what views/observatory.js says of one; its data is what the address
// answers, or what chart.read makes of that. The address gets the filters.
import { on } from '../bus.js';
import { Figure } from './figure.js';

/** The address with the filters behind it: "from=2020&topic=1". */
export const filtered = (address, query) => query ? `${address}${address.includes('?') ? '&' : '?'}${query}` : address;

export function asView(chart, address) {
  const shown = new Map(); // element => what stops it

  async function mount(element, { api, item }) {
    const figure = new Figure(chart), asked = new AbortController();
    let frame = 0, wait = 0;
    figure.root.classList.add('waiting');
    element.replaceChildren(figure.root);
    const silent = on('focus', () => { cancelAnimationFrame(frame); frame = requestAnimationFrame(() => figure.relight()); });
    const watcher = new ResizeObserver(() => {
      if (!figure.width || Math.abs(figure.el.clientWidth - figure.width) < 3) return;
      clearTimeout(wait);
      wait = setTimeout(() => figure.draw(), 120);
    });
    shown.set(element, () => { asked.abort(); silent(); watcher.disconnect(); clearTimeout(wait); cancelAnimationFrame(frame); figure.leave(); });
    const answer = await api(filtered(address, item?.query), { signal: asked.signal });
    if (asked.signal.aborted) return;
    figure.fill(chart.read ? chart.read(answer) : answer);
    await figure.draw();
    if (asked.signal.aborted) return;
    watcher.observe(figure.el);
  }

  function unmount(element) {
    shown.get(element)?.();
    shown.delete(element);
  }

  return { mount, unmount };
}
