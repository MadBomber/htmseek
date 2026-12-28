// What was read of a document at which time, and taking it out of the memory
import { get, post, refresh } from '../api.js';
import { select } from '../bus.js';
import { day, h, plural, toast } from '../ui.js';
import { reread } from '../main.js';
import { section } from './parts.js';

const STATES = { current: 'current', former: '', new: 'on its way into the memory' };

/** After the memory has another set of documents: whatever is on the page is asked for again. */
async function changed(message, back) {
  select(null);
  refresh();
  toast(back ? h('span', message, ' ', h('button.link', { type: 'button', onclick: back }, 'Undo')) : message);
  await reread();
}

const told = work => async event => {
  const button = event.currentTarget;
  button.disabled = true;
  try { await work(); } catch (error) { toast(error.message, true); button.disabled = false; }
};

export const restore = async ({ id, title }) => { await post(`/api/documents/${id}/restore`); await changed(`“${title}” is back.`); };
const forget = async ({ id, title }) => { await post(`/api/documents/${id}/forget`); await changed(`“${title}” is forgotten.`, told(() => restore({ id, title }))); };

/** The versions of an article. It is asked for apart, so that the drawer does not wait for it. */
export function versions(article) {
  const place = h('div.history');
  get(`/api/documents/${article.id}/history`).then(it => place.replaceChildren(...[
    section('Versions', it.sources.join(', '), h('ul.versions', it.versions.map(one => version(it.id, one)))),
    it.notes.length > 0 && h('div', it.notes.map(note => h('p.quiet', note))),
    it.forget && h('div.forget',
      h('button.btn.danger', { type: 'button', title: 'It can be restored from the list of the forgotten', onclick: told(() => forget({ id: it.id, title: article.name })) }, 'Forget this document'),
      h('button.btn.bare', { type: 'button', onclick: told(forgotten) }, 'Forgotten documents'))
  ].filter(Boolean)), () => {}); // the drawer is useful without it
  return place;
}

function version(id, one) {
  const text = h('div.abstract', { hidden: true });
  const read = h('button.btn.bare', { type: 'button', 'aria-expanded': 'false', onclick: told(async () => {
    if (!text.hasChildNodes()) text.append(...(await get(`/api/documents/${id}/versions/${one.number}`)).text.split(/\n\s*\n/).map(part => h('p', part)));
    text.hidden = !text.hidden;
    read.setAttribute('aria-expanded', String(!text.hidden));
    read.textContent = text.hidden ? 'Read' : 'Close';
    read.disabled = false;
  }) }, 'Read');
  return h('li', h('span', day(one.read_at)), h('small', [STATES[one.state], plural(one.characters, 'character')].filter(Boolean).join(', ')), one.state === 'current' ? null : read, text);
}

/** The documents that were forgotten, each with a way back */
export async function forgotten() {
  const { count, documents } = await get('/api/documents/forgotten');
  const dialog = h('dialog.forgotten', { 'aria-label': 'Forgotten documents', onclose: () => dialog.remove(), onclick: event => { if (event.target === dialog) dialog.close(); } },
    h('header', h('h2', 'Forgotten documents'), h('button.btn', { type: 'button', onclick: () => dialog.close() }, 'Close')),
    documents.length ? h('ul', documents.map(one => h('li', h('span', one.title), h('small', `${day(one.forgotten_at)}, by ${one.by}`),
      h('button.btn', { type: 'button', onclick: told(async () => { await restore(one); dialog.close(); }) }, 'Restore')))) : h('p.quiet', 'None. A document you forget is listed here, and can be restored.'),
    count > documents.length && h('p.quiet', `The last ${documents.length} of ${count}.`));
  document.body.append(dialog);
  dialog.showModal();
}
