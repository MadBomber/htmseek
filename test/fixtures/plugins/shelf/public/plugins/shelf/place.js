// The room a book stands in, in the drawer. The facets of an item are a list: [{ key, label, values: [{ text, address }] }]
export const room = item => item?.facets?.find(facet => facet.key === 'room')?.values[0]?.text ?? 'Nowhere';

export function mount(element, { item }) {
  element.textContent = room(item);
}

export function unmount(element) {
  element.replaceChildren();
}
