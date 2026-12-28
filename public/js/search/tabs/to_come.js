// A tab that is not made yet, with a link to the view it takes the place of
import { h } from '../../ui.js';

/** @param what it will show, as a sentence  @param address of the old view  @param name of that */
export const toCome = (what, address, name) => ({
  mount: element => element.append(h('div.empty', h('h2', 'To come'), h('p', what), h('a.btn', { href: address }, name))),
  update() {}
});
