// Gene - Dec, 25, 2026: move splash cleanup out of inline script so CSP can drop unsafe-inline for scripts
window.addEventListener(
  'flutter-first-frame',
  function () {
    var splash = document.getElementById('vaya-splash');
    if (!splash) return;
    splash.style.opacity = '0';
    setTimeout(function () {
      if (splash.parentNode) splash.parentNode.removeChild(splash);
    }, 220);
  },
  { once: true }
);
