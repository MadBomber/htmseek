// The graph of the whole collection had an address of its own, #/graph, and links
// with it are still about. The graph is now that of a search.

/** params: URLSearchParams of such a link. One that names an article leads to that one, open */
export function searchFor(params) {
  const id = /^[1-9]\d{0,17}$/.exec(params.get('article') ?? '')?.[0];
  return id ? `#/search/graph?f=only..${id}&d=${id}` : '#/search/graph';
}
