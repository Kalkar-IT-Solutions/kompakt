{{flutter_js}}
{{flutter_build_config}}

// No service worker: it kept an old build on phones until a second visit.
// One installed by an earlier build is removed, so the next visit loads
// the current build (the host caches 10 minutes).
if ('serviceWorker' in navigator) {
  navigator.serviceWorker.getRegistrations().then((registrations) => {
    for (const registration of registrations) registration.unregister();
  });
}

// Nothing from Google: CanvasKit comes from the build itself
// (flutter build web --no-web-resources-cdn), and the fallback fonts the
// engine would fetch from fonts.gstatic.com for glyphs no bundled font has
// point at our own server instead. That folder is empty on purpose: such a
// glyph shows as a box rather than sending the visitor's address to Google.
_flutter.loader.load({
  config: {
    fontFallbackBaseUrl: 'assets/fallback-fonts/',
  },
});
