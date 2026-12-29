// Where Ask was a view of its own (#/ask), its links still lead to the tab:
//
//   #/ask            a question about the whole collection
//   #/ask?q=text     asks it at once
//   #/ask?page=id    an answer from before
let waiting = null;

/** @param query [string] of the old address  @returns the new one. A question goes along beside it: it is asked once, and not again when the page is loaded again */
export function moved(query = '') {
  const params = new URLSearchParams(query), page = params.get('page');
  waiting = params.get('q')?.trim() || null;
  return `#/search/ask${page ? `?r=${encodeURIComponent(page)}` : ''}`;
}

/** @returns the question that came with an old address, the first time */
export function taken() {
  const question = waiting;
  waiting = null;
  return question;
}
