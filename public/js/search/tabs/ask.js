// A research desk: one question about the documents that match is one page of findings, written by
// a crew of robots that work where the reader can see them. Earlier pages are in a list.
//
// The page that is read is in the address (r=<id>), so it can be copied. It goes with the query it was
// asked with: opening it brings that search back. The crew goes on when the reader leaves.
//
// An answer is a step after the form. The form's entry of the history notes the question, so that Back
// shows it again without asking it, and the answer's entry notes that the form is the step before.
import { events, get, post } from '../../api.js';
import { read } from '../../query.js';
import { h, toast } from '../../ui.js';
import { earlier } from '../../ask/earlier.js';
import { form, offered } from '../../ask/form.js';
import { taken } from '../../ask/moved.js';
import { popover } from '../../ask/popover.js';
import { sheet } from '../../ask/sheet.js';

let open = null;

export function mount(element, { state }) {
  open = desk(element, state);
}
export const update = given => open?.update(given);
export function unmount() { open?.leave(); open = null; }

function style(element) {
  if (document.getElementById('style-ask')) return;
  const shown = () => { element.hidden = false; };
  element.hidden = true;
  document.head.append(Object.assign(document.createElement('link'), { id: 'style-ask', rel: 'stylesheet', href: '/css/ask.css', onload: shown, onerror: shown }));
}

function desk(element, state) {
  const left = new AbortController(), { signal } = left;
  let query = null, answer = null, sheetNow = null, formNow = null, shown = null, streaming = null, asking = false, missing = null, turn = 0;
  style(element);
  const pop = popover(), place = h('div.desk');
  const before = earlier({ state, signal, fresh: another, gone: id => { if (state.now().run === id) withdraw(); } });
  const layout = h('div.layout', before.el, place);
  element.append(layout);
  before.watch(layout);
  before.refresh();

  const tools = { state, pop, ask, stop: () => post('/api/ask/stop').catch(error => toast(error.message, true)), changed: () => before.refresh() };

  function another() {
    if (state.now().run) state.go({ run: null }); else { state.note({}); fresh(); }
    formNow?.el.querySelector('textarea').focus();
  }
  function clear() { place.classList.remove('loading'); pop.hide(); sheetNow?.stop(); sheetNow = formNow = null; }
  function show(made, id) {
    clear();
    sheetNow = made;
    shown = id;
    place.replaceChildren(made.middle, made.side);
    before.mark(id);
    if (place.getBoundingClientRect().top < 0) place.scrollIntoView({ block: 'start' });
  }

  // ── a new question ──

  function fresh(text = '') {
    quit();
    clear();
    turn++;
    shown = null;
    before.mark(null);
    formNow = form({ text, ask });
    formNow.given(query, answer);
    place.replaceChildren(formNow.el, formNow.side);
    formNow.focus();
    offer(formNow, query);
    return formNow;
  }

  async function offer(made, asked) {
    try {
      const { questions } = await state.ask('/api/ask/starters', asked.onPage(1), { signal });
      if (made === formNow) made.offer(offered(asked, questions));
    } catch (error) { if (error.name !== 'AbortError' && made === formNow) made.offer(offered(asked, [])); }
  }

  // ── a run ──

  function quit() { streaming?.abort(); asking = false; }

  // Leaving closes the stream but not the run: the crew goes on, and look() finds it again
  async function follow(url, body, question) {
    streaming?.abort();
    const mine = streaming = new AbortController(), made = sheet(question, tools);
    signal.addEventListener('abort', () => mine.abort(), { signal: mine.signal });
    turn++;
    let begun = false;
    try {
      await events(url, body, (name, event) => {
        if (name === 'start') { begun = true; asking = false; const typed = formNow?.text; show(made, event.id); address(event, typed); }
        made.on(name, event);
      }, { signal: mine.signal });
    } catch (error) {
      if (error.name === 'AbortError') return;
      if (begun) made.fail(`${error.message} The crew may still be working: open this answer again to see.`);
      else throw error;
    }
  }

  // Each answer is a step. One that is opened by its address is there already
  function address({ id, query: asked }, typed = '') {
    const now = state.now(), wanted = read(asked ?? ''), form = now.run === null;
    if (form) state.note({ question: typed });
    state.go({ ...(now.query.onPage(1).equals(wanted) ? {} : { query: wanted }), run: id }, { replace: now.run === id, note: form ? { form } : null });
  }

  // The answer is not there any more, so its address leads to the form: to the one before it, where there is
  // one, as a second would be a step Back that changes nothing. look() draws it
  function withdraw() {
    if (state.noted().form) history.back(); else state.go({ run: null }, { replace: true });
  }

  async function ask(question, after) {
    if (asking) return;
    asking = true;
    formNow?.asking(question);
    try { await follow('/api/ask', { question, after, query: state.now().query.onPage(1).toString() }, question); } catch (error) { asking = false; await refused(question, after, error); }
  }
  // It may be over by now
  const watch = run => follow('/api/ask/follow', {}, run.question).catch(() => { if (!signal.aborted) reopen(run.id, () => signal.aborted); });
  const atWork = () => get('/api/ask/current', { signal }).catch(() => ({}));

  // What was typed stays, with the reason beside it: too many questions, work that is held, a crew that is busy
  async function refused(question, after, error) {
    const busy = await atWork();
    if (signal.aborted) return;
    (sheetNow ?? fresh(question)).say(busy.id ? working(busy, () => instead(question, after)) : h('p.message', error.message));
  }

  const working = (run, mine) => h('div.message.busy', h('p', h('strong', 'The crew takes one question at a time. '), `It is working on “${run.question}”.`),
    h('div.choice', h('button.btn.primary', { type: 'button', onclick: () => watch(run) }, 'Watch it'),
      mine && h('button.btn', { type: 'button', onclick: () => mine().catch(error => { if (!signal.aborted) toast(error.message, true); }) }, 'Stop it and ask mine')));

  async function instead(question, after) {
    await post('/api/ask/stop');
    while ((await get('/api/ask/current', { signal })).id) await new Promise(done => setTimeout(done, 300));
    if (!signal.aborted) ask(question, after);
  }

  // ── what the address says ──

  // typed: what is in a field now. Another search keeps it, unless this entry of the history has a question of its own
  async function look(typed = '') {
    const { run } = state.now(), question = taken();
    if (run && run === shown) return;
    if (question) { fresh(question); ask(question); return; }
    const made = run ? null : fresh(state.noted().question ?? typed);
    if (made && missing) { told(made); return; }
    const mine = ++turn, late = () => mine !== turn || signal.aborted;
    if (run) { quit(); place.classList.add('loading'); }
    const busy = await atWork();
    if (late()) return;
    if (busy.id && busy.id === run) watch(busy);
    else if (run) reopen(run, late);
    else if (busy.id) made.say(working(busy));
  }

  async function reopen(id, late) {
    try {
      const page = await get(`/api/ask/pages/${id}`, { signal });
      if (late()) return;
      const made = sheet(page.question, tools);
      show(made, page.id);
      made.fill(page);
      address(page);
    } catch (error) {
      if (error.name === 'AbortError' || late()) return;
      missing = error.message;
      if (state.now().run) withdraw(); else told(fresh(formNow?.text));
    }
  }
  function told(made) { made.say(h('p.message', missing)); missing = null; }

  // A change of the query comes through update(), which has the answer too
  state.watch((now, was) => { if (now.view === 'search' && now.tab === 'ask' && now.query.equals(was.query) && now.run !== was.run) look(); }, { signal });

  return {
    update(given) {
      const changed = !query || !given.query.onPage(1).equals(query.onPage(1));
      ({ query, answer } = given);
      if (changed) look(formNow?.text ?? sheetNow?.typed);
      formNow?.given(query, answer);
    },
    leave() { left.abort(); quit(); clear(); before.stop(); }
  };
}
