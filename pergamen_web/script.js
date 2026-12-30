(function () {
  const root = document.documentElement;
  const modeBtn = document.getElementById('mode-switch');

  function syncThemeAria() {
    const isDark = (root.dataset.theme || 'dark') === 'dark';
    if (modeBtn) {
      modeBtn.setAttribute('aria-label', isDark ? 'Világos mód' : 'Sötét mód');
    }
  }

  if (modeBtn) {
    modeBtn.addEventListener('click', function () {
      const next = (root.dataset.theme || 'dark') === 'dark' ? 'light' : 'dark';
      root.dataset.theme = next;
      try {
        localStorage.setItem('theme', next);
      } catch (_) {}
      syncThemeAria();
    });
  }
  syncThemeAria();

  // Viewport scale variable --k (1920x1080 reference stage from firka.app)
  function updateCanvasScale() {
    const k = Math.min(1, window.innerHeight / 1080, window.innerWidth / 1200);
    root.style.setProperty('--k', String(k));
  }
  updateCanvasScale();

  // Desktop scroll choreography for sticky phone-rig, doodles & pinned 'more' list
  const heroSection = document.getElementById('top');
  const phoneRig = document.getElementById('phone-rig');
  const heroBorder = document.getElementById('phone-hero-border');
  const stepFrames = Array.from(document.querySelectorAll('.js-step-frame'));
  const moreFrame = document.getElementById('more-frame');
  const moreTrack = document.getElementById('more-track');
  const moreTitle = document.getElementById('more-title');
  const moreItems = Array.from(document.querySelectorAll('.js-more-item'));
  const doodles = Array.from(document.querySelectorAll('.js-doodle'));
  const phoneStickers = Array.from(document.querySelectorAll('.js-phone-sticker'));

  const STEP_DOODLES = ['loops', 'squiggle', 'calendar', 'zigzag', 'zigzag', 'zigzag'];
  const MORE_OFFSETS = [0, 193, 428];
  const HERO_SCALE = 750 / 374;

  function updateShowcase() {
    if (!heroSection || !phoneRig || window.innerWidth <= 899) return;

    const heroRect = heroSection.getBoundingClientRect();
    const heroH = Math.max(1, heroRect.height);
    const progress = Math.min(1, Math.max(0, -heroRect.top / heroH));
    const t = Math.min(1, Math.max(0, progress / 0.5));

    const x = 268 * (1 - t);
    const y = 1103 * (1 - t);
    const scale = HERO_SCALE + (1 - HERO_SCALE) * t;
    phoneRig.style.transform = 'translate3d(' + x.toFixed(2) + 'px, ' + y.toFixed(2) + 'px, 0) scale(' + scale.toFixed(5) + ')';

    if (heroBorder) {
      heroBorder.style.opacity = String((1 - t).toFixed(3));
    }

    const showDoodles = progress >= 0.5;
    const midY = window.innerHeight * 0.5;
    let activeStep = 0;

    for (let idx = 0; idx < stepFrames.length; idx++) {
      if (stepFrames[idx].getBoundingClientRect().top <= midY) {
        activeStep = idx;
      }
    }

    if (activeStep === 3 && moreFrame) {
      const stepH = window.innerHeight * 0.6;
      const scrolled = -moreFrame.getBoundingClientRect().top;
      const extra = Math.min(2, Math.max(0, Math.floor(scrolled / stepH + 0.5)));
      activeStep = 3 + extra;
    }

    const targetDoodle = STEP_DOODLES[activeStep] || 'loops';
    for (const d of doodles) {
      const match = showDoodles && d.dataset.doodle === targetDoodle;
      d.classList.toggle('is-active', match);
    }

    for (const st of phoneStickers) {
      st.style.display = activeStep === 0 ? '' : 'none';
    }

    const moreIdx = Math.max(0, activeStep - 3);
    if (moreTrack) {
      moreTrack.style.translate = '0 ' + (-MORE_OFFSETS[moreIdx]) + 'px';
    }
    if (moreTitle) {
      moreTitle.classList.toggle('is-active', moreIdx === 0);
    }
    for (let j = 0; j < moreItems.length; j++) {
      moreItems[j].classList.toggle('is-active', j === moreIdx);
    }
  }

  let ticking = false;
  function requestTick() {
    if (!ticking) {
      ticking = true;
      window.requestAnimationFrame(function () {
        ticking = false;
        updateShowcase();
      });
    }
  }

  window.addEventListener('scroll', requestTick, { passive: true });
  window.addEventListener('resize', function () {
    updateCanvasScale();
    updateShowcase();
  });
  updateShowcase();

  // Live GitHub Releases sync so version & direct APK/IPA links always stay current
  fetch('https://api.github.com/repos/materadetzky/pergamen/releases/latest')
    .then(function (r) { return r.ok ? r.json() : null; })
    .then(function (rel) {
      if (!rel || !rel.tag_name) return;
      const tag = rel.tag_name.startsWith('v') ? rel.tag_name : ('v' + rel.tag_name);
      document.querySelectorAll('.js-ver').forEach(function (el) {
        el.textContent = tag;
      });
      const assets = Array.isArray(rel.assets) ? rel.assets : [];
      const apk = assets.find(function (a) { return a.name && a.name.endsWith('.apk'); });
      const troll = assets.find(function (a) { return a.name && a.name.includes('TrollStore') && a.name.endsWith('.ipa'); });
      const ipa = assets.find(function (a) {
        return a.name && a.name.endsWith('.ipa') && !a.name.includes('TrollStore') && !a.name.includes('NoExtensions');
      });
      if (apk && apk.browser_download_url) {
        document.querySelectorAll('.js-apk-link').forEach(function (el) { el.href = apk.browser_download_url; });
      }
      if (ipa && ipa.browser_download_url) {
        document.querySelectorAll('.js-ipa-link').forEach(function (el) { el.href = ipa.browser_download_url; });
      }
      if (troll && troll.browser_download_url) {
        document.querySelectorAll('.js-troll-link').forEach(function (el) { el.href = troll.browser_download_url; });
      }
    })
    .catch(function () {});
})();
