// The room a book stands in, in the drawer
export function mount(element, { item }) {
  element.textContent = item?.facets?.room ?? 'Nowhere';
}

export function unmount(element) {
  element.replaceChildren();
}
