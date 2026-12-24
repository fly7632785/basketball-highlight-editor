(function () {
  var backTop = document.getElementById('back-top');
  var links = Array.prototype.slice.call(document.querySelectorAll('.tabs .toc-link'));
  var sections = links.map(function (a) { return document.getElementById(a.hash.slice(1)); });

  function onScroll() {
    backTop.classList.toggle('visible', window.scrollY > 600);
    var current = -1;
    for (var i = 0; i < sections.length; i++) {
      if (sections[i].getBoundingClientRect().top <= 140) current = i;
    }
    links.forEach(function (a, i) { a.classList.toggle('active', i === current); });
  }

  // 直接打开 #shortcuts 这类折叠块链接时，把它展开
  function openTarget() {
    var el = document.getElementById(location.hash.slice(1));
    if (el && el.tagName === 'DETAILS') el.open = true;
  }

  window.addEventListener('scroll', onScroll, { passive: true });
  window.addEventListener('hashchange', openTarget);
  openTarget();
  onScroll();
})();
