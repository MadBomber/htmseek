// What a script of a plugin may import from the core: this file, and nothing else under /js/.
// The other files there are the core's own and may change; these names stay. What a view is
// given when it is mounted (context) is said in components/extensions.js, and the whole list
// in docs/writing-plugins/api.md. test/htmseek_plugins/names_test.rb holds the scripts of the
// plugins to it, and plugin_test.mjs holds this file to its list.
//
//   import { h, href, plural } from '/js/plugin.js';

// Elements and words
//   h('button.link', { type: 'button', onclick }, 'More')   an element: tag.classes, attributes, children
//   count(1234)            "1,234"
//   plural(2, 'document')  "2 documents"; plural(1, 'body', 'bodies')
//   capital('oslo')        "Oslo"
//   list(['a', 'b', 'c'])  "a, b and c"
//   day('2024-03-01')      "Mar 1, 2024"; "" for nothing
export { h, count, plural, capital, day } from './ui.js';
export { list } from './observatory/parts.js';

// Addresses
//   href({ query: query.with(filter('facet', 'authors', 'Ann Lee')) })   the address of the page with that changed;
//   also { tab: 'graph' }. For a link; to narrow at a click, context.narrow(filter)
export { href } from './state.js';

// A query, as context.query is one
//   queryOf('q=shade&f=facet.room.hall')   what an address says after the "?": for a link to another search, and
//   for the tests of a script, which have no page to be given one by. It never throws: what cannot be read is left out
export { read as queryOf } from './query.js';

// A chart in the frame of the core's own, for the slot "observatory"
//   const view = asView(chart, '/api/x/shelf/rooms');   asks the address with the present query, and draws
//   export const mount = view.mount, update = view.update, unmount = view.unmount;
// chart: name, title, about, empty(data), none(data), says(data), spec({ data, width }) in Vega-Lite,
// click(datum, context), table(data, context); see observatory/figure.js
export { asView } from './observatory/extension.js';

// For the marks of a chart: colours of the theme by name, which follow dark and light, and text cut to a width
//   INK      text            FIELD   the ground behind the marks
//   ARTICLE  a document      SPAN    a line that joins marks
//   fit('A long name', 120)  "A long…": cut to so many pixels in the charts' font, at a word when it can
export { tipped } from './tips.js';
export { INK, FIELD, ARTICLE, SPAN, fit } from './observatory/parts.js';
