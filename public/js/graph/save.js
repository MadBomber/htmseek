// The graph as a file to take away. The server makes the page (Htmseek::Export), with everything in it but how the
// reader has turned the picture: only this page knows that, and writes it in before the browser keeps the file.

const EMPTY = '<script type="application/json" id="kept">null</script>';

/** The page with what is kept of this one. No "<" of it is left as such, so that nothing can end the element */
export function filled(page, kept) {
  if (page.split(EMPTY).length !== 2) throw new Error('The server sent no graph that could be kept.');
  return page.replace(EMPTY, () => EMPTY.replace('null', () => JSON.stringify(kept).replaceAll('<', '\\u003c')));
}

/** What the server calls the file */
export const named = header => header?.match(/filename="([^"]+)"/)?.[1] ?? 'graph.html';

// The browser keeps what a link with a name leads to. The address is given back later: Safari reads it after the click
function keep(text, name) {
  const address = URL.createObjectURL(new Blob([text], { type: 'text/html' })), link = Object.assign(document.createElement('a'), { href: address, download: name });
  document.body.append(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(address), 60000);
}

/** @param kept  { standing: of Picture#standing, theme, searched: [text], asked: whether the search itself is in the picture, hidden } */
export async function save(address, kept, { signal, put = keep } = {}) {
  const response = await fetch(address, { signal }).catch(error => { throw error.name === 'AbortError' ? error : new Error('The HTMseek server does not answer. Is it still running?'); });
  if (!response.ok) throw new Error((await response.json().catch(() => ({}))).error || `The server answered ${response.status}.`);
  put(filled(await response.text(), kept), named(response.headers.get('content-disposition')));
}
