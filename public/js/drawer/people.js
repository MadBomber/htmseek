/** Who made a document, in one line; null when nobody is named, or when a view of a plugin says it instead.
 * @param {string[]} names
 * @param {{replaces?: string}[]} views those of the drawer */
export const said = (names, views) => names.length > 0 && !views.some(view => view.replaces === 'people') ? names.join(', ') : null;
