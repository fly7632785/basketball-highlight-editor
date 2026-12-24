(function () {
  var mobileToc = document.getElementById('mobile-toc');
  var mobileBtn = document.getElementById('mobile-toc-btn');
  var mobileCurrent = document.getElementById('mobile-toc-current');
  var backTop = document.getElementById('back-top');

  var tocLinks = Array.prototype.slice.call(
    document.querySelectorAll('.toc-link[href^="#"]')
  );

  var sectionMap = new Map();
  tocLinks.forEach(function (link) {
    var id = link.getAttribute('href').slice(1);
    if (!id || sectionMap.has(id)) return;
    var el = document.getElementById(id);
    if (el) sectionMap.set(id, el);
  });

  var sections = Array.from(sectionMap.values());

  function setActive(id) {
    var label = '';
    tocLinks.forEach(function (link) {
      var matched = link.getAttribute('href') === '#' + id;
      link.classList.toggle('active', matched);
      if (matched && !label) {
        label = (link.dataset.label || link.textContent || '').trim();
      }
    });
    if (mobileCurrent && label) {
      mobileCurrent.textContent = label;
    }
  }

  function closeMobileToc() {
    if (!mobileToc || !mobileBtn) return;
    mobileToc.classList.remove('open');
    mobileBtn.setAttribute('aria-expanded', 'false');
  }

  if (mobileBtn && mobileToc) {
    mobileBtn.addEventListener('click', function () {
      var willOpen = !mobileToc.classList.contains('open');
      mobileToc.classList.toggle('open', willOpen);
      mobileBtn.setAttribute('aria-expanded', String(willOpen));
    });

    mobileToc.addEventListener('click', function (event) {
      if (event.target.closest('a[href^="#"]')) {
        closeMobileToc();
      }
    });

    document.addEventListener('keydown', function (event) {
      if (event.key === 'Escape') closeMobileToc();
    });
  }

  var ticking = false;
  function updateOnScroll() {
    ticking = false;
    var y = window.scrollY || window.pageYOffset || 0;

    if (backTop) {
      backTop.classList.toggle('visible', y > 480);
    }

    if (!sections.length) return;
    var offset = window.innerWidth <= 1040 ? 128 : 96;
    var currentId = sections[0].id;
    for (var i = 0; i < sections.length; i++) {
      var rect = sections[i].getBoundingClientRect();
      if (rect.top <= offset) {
        currentId = sections[i].id;
      } else {
        break;
      }
    }
    if (
      window.innerHeight + y >= document.documentElement.scrollHeight - 24 &&
      sections.length
    ) {
      currentId = sections[sections.length - 1].id;
    }
    setActive(currentId);
  }

  window.addEventListener(
    'scroll',
    function () {
      if (!ticking) {
        ticking = true;
        window.requestAnimationFrame(updateOnScroll);
      }
    },
    { passive: true }
  );

  window.addEventListener('hashchange', function () {
    var id = window.location.hash.slice(1);
    if (id && sectionMap.has(id)) setActive(id);
  });

  if (window.location.hash) {
    var initial = window.location.hash.slice(1);
    if (sectionMap.has(initial)) setActive(initial);
  } else if (sections.length) {
    setActive(sections[0].id);
  }
  updateOnScroll();
})();
