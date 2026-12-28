// Runs before the first paint, so it is no module. The server has put the theme
// that was chosen on the root element; for "system" it cannot know which one.
(function (root) {
  if (root.dataset.themeChoice === 'system') root.dataset.theme = matchMedia('(prefers-color-scheme: light)').matches ? 'light' : 'dark';
})(document.documentElement);
