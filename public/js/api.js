// Asking the server. Every call throws an Error with a readable message; when the server refused, status is its number.

const kept = new Map();
const meta = name => globalThis.document?.querySelector(`meta[name="${name}"]`)?.content;

/** What the server says about the collection and what is installed (lib/htmseek/manifest.rb):
 *  collection, views, facets, kinds, vocabularies, themes, wording, longest_question, graph_limit. */
export const manifest = JSON.parse(globalThis.document?.getElementById('htmseek')?.textContent || '{}');

/** The address of something of this collection: scoped('/api/graph') is '/c/sleep/api/graph'.
 *  The functions below do it themselves. */
export const scoped = path => `${manifest.collection?.path ?? ''}${path}`;

/** Whether someone is signed in. Only the server decides what is allowed; this hides what would be refused. */
export const signedIn = meta('signed-in') === 'true';

async function answer(response) {
  const body = await response.json().catch(() => ({}));
  if (!response.ok) throw Object.assign(new Error(body.error || `The server answered ${response.status}.`), { status: response.status });
  return body;
}

const send = (url, method, body, signal) => fetch(scoped(url), {
  method, signal, headers: { 'Content-Type': 'application/json', 'X-CSRF-Token': meta('csrf-token') ?? '' }, body: JSON.stringify(body ?? {})
}).catch(error => { throw error.name === 'AbortError' ? error : new Error('The HTMseek server does not answer. Is it still running?'); });

/** GET JSON of the collection: get('/api/results'). With {keep: true} the answer is kept until refresh(). */
export function get(url, { keep = false, signal } = {}) {
  if (keep && kept.has(url)) return kept.get(url);
  const asked = fetch(scoped(url), { signal })
    .catch(error => { throw error.name === 'AbortError' ? error : new Error('The HTMseek server does not answer. Is it still running?'); })
    .then(answer);
  if (keep) { kept.set(url, asked); asked.catch(() => kept.delete(url)); }
  return asked;
}
export const post = (url, body, { signal } = {}) => send(url, 'POST', body, signal).then(answer);
export const remove = url => send(url, 'DELETE').then(answer);
export const refresh = () => kept.clear();

/** POST and read server-sent events: on(name, payload) for each. Resolves at the end.
 *  The server's "failure" event becomes a thrown Error. */
export async function events(url, body, on, { signal } = {}) {
  const response = await send(url, 'POST', body, signal);
  if (!response.ok) return answer(response);
  const reader = response.body.pipeThrough(new TextDecoderStream()).getReader();
  let rest = '';
  for (;;) {
    const { value, done } = await reader.read();
    if (done) return undefined;
    const parts = (rest + value).split('\n\n');
    rest = parts.pop();
    for (const part of parts) {
      const name = part.match(/^event: (.*)$/m)?.[1], data = part.match(/^data: (.*)$/m)?.[1];
      if (!name) continue;
      const payload = data ? JSON.parse(data) : {};
      if (name === 'failure') throw new Error(payload.error);
      on(name, payload);
    }
  }
}
