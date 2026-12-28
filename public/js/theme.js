// Which theme the page has. It runs before the first paint, so it is no module.
// The server has put the choice on the root element; for "system" it cannot
// know which theme that is. The switch in the rail (shared/_theme_switch) is
// acted on here, and "themechange" is dispatched whenever the theme changes.
(function (root) {
  const light = matchMedia('(prefers-color-scheme: light)');

  const themeFor = choice => choice === 'system' ? (light.matches ? 'light' : 'dark') : choice;

  function paint() {
    const next = themeFor(root.dataset.themeChoice);
    if (!next || root.dataset.theme === next) return;
    root.dataset.theme = next;
    dispatchEvent(new Event('themechange'));
  }

  function choose(choice) {
    document.cookie = `theme=${encodeURIComponent(choice)}; path=/; max-age=31536000; samesite=lax`;
    root.dataset.themeChoice = choice;
    paint();
  }

  paint();
  light.addEventListener('change', paint);
  // on the document: the switch is not there yet, and Turbo replaces it
  document.addEventListener('change', event => {
    if (event.target.matches?.('[data-theme-switch]')) choose(event.target.value);
  });
})(document.documentElement);
