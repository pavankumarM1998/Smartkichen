{{flutter_js}}
{{flutter_build_config}}

// Starts the app. Flutter's own offline worker is not used: waiting for it
// costs seconds on a first visit. sw.js takes over once the app is running.
(() => {
  const start = document.getElementById('start');
  const trouble = () => {
    start.classList.add('stuck');
    document.getElementById('trouble').hidden = false;
  };
  addEventListener('flutter-first-frame', () => {
    start.classList.add('done');
    setTimeout(() => start.remove(), 400);
    const worker = navigator.serviceWorker;
    if (!worker) return;
    // What this visit has loaded already, so that the next one works without internet.
    const keep = () => {
      const have = performance.getEntriesByType('resource').map((e) => e.name).filter((u) => u.startsWith(location.origin));
      worker.controller?.postMessage({ keep: [...new Set(have)] });
    };
    // Again when sw.js takes over for the first time or after an update, and for what was on its way just then.
    worker.addEventListener('controllerchange', () => {
      keep();
      setTimeout(keep, 8000);
    });
    worker.register('sw.js').catch(() => {});
  }, { once: true });

  _flutter.loader.load({
    config: { canvasKitBaseUrl: 'canvaskit/' },
    onEntrypointLoaded: (engine) => engine.initializeEngine().then((app) => app.runApp()).catch((e) => {
      console.error(e);
      trouble();
    }),
  }).catch((e) => {
    console.error(e);
    trouble();
  });
  addEventListener('error', (e) => { if (e.target?.tagName === 'SCRIPT') trouble(); }, true);
})();
