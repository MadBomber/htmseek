// What was read of a document at which time, and taking it out of the memory
import { get, post } from '../api.js';
import { select } from '../bus.js';
import { go, now } from '../state.js';
import { day, h, plural, toast } from '../ui.js';
import { reread } from '../main.js';
import { section } from './parts.js';

const UNDO = 10_000; // milliseconds to press it
const STATES = { current: 'current', former: '', new: 'on its way into the memory' };

/** After the memory has another set of documents: whatever is on the page is asked for again. */
async function changed(message, back) {
  // It is no step: going back would open what is not there any more
  now().open === null ? select(null) : go({ open: null }, { replace: true });
  back ? toast(h('span', message, ' ', h('button.link', { type: 'button', onclick: back }, 'Undo')), false, UNDO) : toast(message);
  await reread();
}

/** For a button: it waits for the work, and says what went wrong */
export const told = work => async event => {
  const button = event.currentTarget;
  button.disabled = true;
  try { await work(); } catch (error) { toast(error.message, true); }
  button.disabled = false;
};

export const restore = async ({ id, title }) => { await post(`/api/documents/${id}/restore`); await changed(`“${title}” is back.`); };
const forget = async ({ id, title }) => { await post(`/api/documents/${id}/forget`); await changed(`“${title}” is forgotten.`, told(() => restore({ id, title }))); };

/** Asks once more. @returns whether it shall be forgotten; Esc and a click beside it say no */
export function sure(title) {
  return new Promise(done => {
    const dialog = h('dialog.sure', { 'aria-labelledby': 'sure', onclose: () => { dialog.remove(); done(dialog.returnValue === 'yes'); }, onclick: event => { if (event.target === dialog) dialog.close(); } },
      h('h2', { id: 'sure' }, 'Forget this document?'), h('p', `“${title}” leaves every search, count and graph at once, for everybody. Its source does not bring it back.`),
      h('p.quiet', 'It can be restored from the list of the forgotten.'),
      h('div.actions', h('button.btn', { type: 'button', onclick: () => dialog.close() }, 'Keep it'), h('button.btn.danger', { type: 'button', onclick: () => dialog.close('yes') }, 'Forget it')));
    document.body.append(dialog);
    dialog.showModal();
  });
}

/** The versions of an article. It is asked for apart, so that the drawer does not wait for it. */
export function versions(article) {
  const place = h('div.history');
  get(`/api/documents/${article.id}/history`).then(it => place.replaceChildren(...[
    section('Versions', it.sources.join(', '), h('ul.versions', it.versions.map(one => version(it.id, one)))),
    it.notes.length > 0 && h('div', it.notes.map(note => h('p.quiet', note))),
    it.forget && h('div.forget',
      h('button.btn.danger', { type: 'button', onclick: told(async () => { if (await sure(article.name)) await forget({ id: it.id, title: article.name }); }) }, 'Forget this document'),
      h('a.btn.bare', { href: '#/forgotten' }, 'Forgotten documents'))
  ].filter(Boolean)), () => {}); // the drawer is useful without it
  return place;
}

function version(id, one) {
  const text = h('div.document-text', { hidden: true });
  const read = h('button.btn.bare', { type: 'button', 'aria-expanded': 'false', onclick: told(async () => {
    if (!text.hasChildNodes()) text.append(...(await get(`/api/documents/${id}/versions/${one.number}`)).text.split(/\n\s*\n/).map(part => h('p', part)));
    text.hidden = !text.hidden;
    read.setAttribute('aria-expanded', String(!text.hidden));
    read.textContent = text.hidden ? 'Read' : 'Close';
  }) }, 'Read');
  return h('li', h('span', day(one.read_at)), h('small', [STATES[one.state], plural(one.characters, 'character')].filter(Boolean).join(', ')), one.state === 'current' ? null : read, text);
}
