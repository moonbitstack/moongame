/* moongame documentation site: paper settings, language, scroll chrome, live cards. */
(function () {
  "use strict";

  var doc = document.documentElement;
  var store = {
    get: function (key) {
      try {
        return window.sessionStorage.getItem(key);
      } catch (err) {
        return null;
      }
    },
    set: function (key, value) {
      try {
        window.sessionStorage.setItem(key, value);
      } catch (err) {
        /* sessionStorage can be unavailable; the choice still applies for this page. */
      }
    }
  };
  var boot = window.__mgBoot || {
    theme: "system",
    tz: "",
    lang: (function () {
      var preferred = (navigator.languages && navigator.languages[0]) || navigator.language || "en";
      return String(preferred).toLowerCase().indexOf("zh") === 0 ? "zh" : "en";
    })()
  };
  var reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)");

  function $(selector, scope) {
    return (scope || document).querySelector(selector);
  }
  function $$(selector, scope) {
    return Array.prototype.slice.call((scope || document).querySelectorAll(selector));
  }
  function pad2(n) {
    return (n < 10 ? "0" : "") + n;
  }
  function isValidZone(zone) {
    if (!zone) return false;
    try {
      new Intl.DateTimeFormat("en-GB", { timeZone: zone }).format(new Date());
      return true;
    } catch (err) {
      return false;
    }
  }
  function browserZone() {
    try {
      return Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC";
    } catch (err) {
      return "UTC";
    }
  }

  /* ---------- language ---------- */

  var lang = boot.lang === "zh" ? "zh" : "en";

  function applyLang(next) {
    lang = next === "zh" ? "zh" : "en";
    doc.setAttribute("lang", lang === "zh" ? "zh-CN" : "en");
    doc.setAttribute("data-lang", lang);
    $$("[data-zh]").forEach(function (el) {
      if (!el.hasAttribute("data-en")) {
        el.setAttribute("data-en", el.textContent);
      }
      el.textContent = lang === "zh" ? el.getAttribute("data-zh") : el.getAttribute("data-en");
    });
    $$("[data-zh-html]").forEach(function (el) {
      if (!el.hasAttribute("data-en-html")) {
        el.setAttribute("data-en-html", el.innerHTML);
      }
      el.innerHTML = lang === "zh" ? el.getAttribute("data-zh-html") : el.getAttribute("data-en-html");
    });
    $$("[data-lang-opt]").forEach(function (btn) {
      btn.setAttribute("aria-pressed", btn.getAttribute("data-lang-opt") === lang ? "true" : "false");
    });
    var toggle = $("#lang-toggle");
    if (toggle) {
      toggle.textContent = lang === "zh" ? "EN" : "中文";
      toggle.setAttribute("aria-label", lang === "zh" ? "Switch to English" : "切换到中文");
    }
  }

  function setLang(next, remember) {
    applyLang(next);
    if (remember) {
      store.set("mg-lang", lang);
    }
  }

  /* ---------- theme and timezone ---------- */

  var theme = boot.theme || store.get("mg-theme") || "system";
  if (["system", "light", "dark", "scheduled"].indexOf(theme) < 0) {
    theme = "system";
  }
  var zone = store.get("mg-tz") || boot.tz || browserZone();
  if (!isValidZone(zone)) {
    zone = browserZone();
  }
  var systemDark = window.matchMedia("(prefers-color-scheme: dark)");

  function zoneHour(zoneName) {
    try {
      var parts = new Intl.DateTimeFormat("en-GB", {
        timeZone: zoneName,
        hour: "2-digit",
        minute: "2-digit",
        hourCycle: "h23"
      }).formatToParts(new Date());
      var out = { hour: 12, minute: 0, text: "" };
      parts.forEach(function (part) {
        if (part.type === "hour") out.hour = parseInt(part.value, 10);
        if (part.type === "minute") out.minute = parseInt(part.value, 10);
      });
      out.text = pad2(out.hour) + ":" + pad2(out.minute);
      return out;
    } catch (err) {
      return { hour: 12, minute: 0, text: "12:00" };
    }
  }
  function resolveTheme() {
    if (theme === "light" || theme === "dark") return theme;
    if (theme === "scheduled") {
      var t = zoneHour(zone);
      return t.hour >= 7 && t.hour < 19 ? "light" : "dark";
    }
    return systemDark.matches ? "dark" : "light";
  }
  function updateTzStatus(valid) {
    var hint = $("#tz-status");
    if (!hint) return;
    if (valid === false) {
      hint.textContent = lang === "zh"
        ? "无法识别这个 IANA 时区，请输入如 Asia/Shanghai 或 Europe/Berlin 的名称。"
        : "That is not a known IANA time zone. Try Asia/Shanghai or Europe/Berlin.";
      hint.setAttribute("data-lang-note", "invalid");
      return;
    }
    var t = zoneHour(zone);
    var phase = "";
    if (theme === "scheduled") {
      phase = t.hour >= 7 && t.hour < 19
        ? (lang === "zh" ? " · 处于白天纸面 (07:00–19:00)" : " · daylight sheet (07:00–19:00)")
        : (lang === "zh" ? " · 处于夜色纸面 (19:00–07:00)" : " · night sheet (19:00–07:00)");
    }
    hint.textContent = (lang === "zh" ? "当前时区 " : "Time zone ") + zone + " · " + t.text + phase;
  }
  function applyTheme() {
    doc.setAttribute("data-theme", resolveTheme());
    $$("[data-theme-opt]").forEach(function (btn) {
      btn.setAttribute("aria-pressed", btn.getAttribute("data-theme-opt") === theme ? "true" : "false");
    });
    updateTzStatus();
  }
  function setTheme(next, remember) {
    if (["system", "light", "dark", "scheduled"].indexOf(next) < 0) return;
    theme = next;
    if (remember) store.set("mg-theme", theme);
    applyTheme();
  }
  systemDark.addEventListener("change", function () {
    if (theme === "system") applyTheme();
  });
  window.setInterval(function () {
    if (theme === "scheduled") applyTheme();
    else updateTzStatus();
  }, 30000);

  /* ---------- settings drawer ---------- */

  function setDrawer(open) {
    var drawer = $("#settings-drawer");
    var toggle = $("#settings-toggle");
    if (!drawer) return;
    drawer.classList.toggle("is-open", open);
    drawer.setAttribute("aria-hidden", open ? "false" : "true");
    if (toggle) toggle.setAttribute("aria-expanded", open ? "true" : "false");
    if (open) {
      var focusable = drawer.querySelector("button, input");
      if (focusable) focusable.focus({ preventScroll: true });
    } else if (toggle) {
      toggle.focus({ preventScroll: true });
    }
  }

  /* ---------- scroll chrome ---------- */

  function onScroll() {
    doc.classList.toggle("at-top", window.scrollY === 0);
    if (!reduceMotion.matches) {
      var shift = Math.min(window.scrollY * 0.06, 34);
      $$("[data-parallax]").forEach(function (el) {
        var factor = parseFloat(el.getAttribute("data-parallax")) || 1;
        el.style.transform = "translate3d(0," + (shift * factor).toFixed(1) + "px,0)";
      });
    }
  }

  /* ---------- selection and drag guards ---------- */

  function isEditable(target) {
    if (!target || !target.tagName) return false;
    var tag = target.tagName.toLowerCase();
    return tag === "input" || tag === "textarea" || tag === "select" || target.isContentEditable;
  }

  function guardSelection() {
    document.addEventListener("dragstart", function (event) {
      var target = event.target;
      if (target && target.closest && target.closest("img, svg, canvas, a")) {
        event.preventDefault();
      }
    });
    document.addEventListener("keydown", function (event) {
      if (!(event.key && (event.key.toLowerCase() === "a" || event.key === "A"))) return;
      if (!(event.ctrlKey || event.metaKey) || event.altKey) return;
      if (isEditable(event.target)) return;
      var block = event.target && event.target.closest ? event.target.closest("pre, code") : null;
      if (block) {
        var pre = block.tagName.toLowerCase() === "pre" ? block : block.closest("pre");
        var node = pre || block;
        var range = document.createRange();
        range.selectNodeContents(node);
        var sel = window.getSelection();
        sel.removeAllRanges();
        sel.addRange(range);
        event.preventDefault();
        return;
      }
      event.preventDefault();
    });
  }

  /* ---------- reveal and toc ---------- */

  function setupReveal() {
    var items = $$(".rise");
    if (!items.length) return;
    if (!("IntersectionObserver" in window) || reduceMotion.matches) {
      return;
    }
    doc.classList.add("reveal-ready");
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (entry.isIntersecting) {
          entry.target.classList.add("in");
          io.unobserve(entry.target);
        }
      });
    }, { rootMargin: "0px 0px -8% 0px", threshold: 0.06 });
    items.forEach(function (el) {
      io.observe(el);
    });
  }

  function setupToc() {
    var links = $$(".toc a[href^='#']");
    if (!links.length) return;
    var map = {};
    links.forEach(function (a) {
      map[a.getAttribute("href").slice(1)] = a;
    });
    var chapters = Object.keys(map).map(function (id) {
      return document.getElementById(id);
    }).filter(Boolean);
    if (!chapters.length || !("IntersectionObserver" in window)) return;
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (!entry.isIntersecting) return;
        links.forEach(function (a) {
          a.classList.toggle("is-active", a === map[entry.target.id]);
        });
      });
    }, { rootMargin: "-18% 0px -68% 0px", threshold: 0 });
    chapters.forEach(function (ch) {
      io.observe(ch);
    });
  }

  /* ---------- copy buttons ---------- */

  function setupCopy() {
    $$("[data-copy]").forEach(function (btn) {
      btn.addEventListener("click", function () {
        var text = btn.getAttribute("data-copy");
        var done = function () {
          var old = btn.getAttribute("data-label") || btn.textContent;
          btn.setAttribute("data-label", old);
          btn.textContent = lang === "zh" ? "已复制" : "Copied";
          window.setTimeout(function () {
            btn.textContent = old;
          }, 1400);
        };
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(text).then(done, done);
        } else {
          done();
        }
      });
    });
  }

  /* ---------- ANSI output presentation (for TTY backend preview) ---------- */

  function escapeHtml(text) {
    return String(text).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  }

  function renderAnsi(src, rows, cols) {
    var grid = [];
    for (var r = 0; r < rows; r++) {
      var row = [];
      for (var c = 0; c < cols; c++) {
        row.push({ ch: " ", fg: null, bg: null, bold: false });
      }
      grid.push(row);
    }
    var cr = 0;
    var cc = 0;
    var fg = null;
    var bg = null;
    var bold = false;
    var i = 0;
    while (i < src.length) {
      var ch = src.charAt(i);
      if (ch === "\u001b" && src.charAt(i + 1) === "[") {
        var j = i + 2;
        while (j < src.length && !/[A-Za-z]/.test(src.charAt(j))) j++;
        var params = src.slice(i + 2, j);
        var cmd = src.charAt(j);
        i = j + 1;
        if (cmd === "H") {
          var hp = params.split(";").map(function (x) { return parseInt(x, 10) || 1; });
          cr = Math.max(0, (hp[0] || 1) - 1);
          cc = Math.max(0, (hp[1] || 1) - 1);
        } else if (cmd === "m") {
          var ps = params === "" ? [0] : params.split(";").map(function (x) { return parseInt(x, 10) || 0; });
          var k = 0;
          while (k < ps.length) {
            var v = ps[k++];
            if (v === 0) {
              fg = null;
              bg = null;
              bold = false;
            } else if (v === 1) {
              bold = true;
            } else if (v === 38 && ps[k] === 2) {
              fg = "rgb(" + ps[k + 1] + "," + ps[k + 2] + "," + ps[k + 3] + ")";
              k += 4;
            } else if (v === 48 && ps[k] === 2) {
              bg = "rgb(" + ps[k + 1] + "," + ps[k + 2] + "," + ps[k + 3] + ")";
              k += 4;
            } else if (v === 39) {
              fg = null;
            } else if (v === 49) {
              bg = null;
            }
          }
        }
        continue;
      }
      i++;
      if (ch === "\n") {
        cr++;
        cc = 0;
        continue;
      }
      if (ch === "\r") {
        cc = 0;
        continue;
      }
      if (cr >= 0 && cr < rows && cc >= 0 && cc < cols) {
        grid[cr][cc] = { ch: ch, fg: fg, bg: bg, bold: bold };
      }
      cc++;
    }
    var out = '<div class="tty-grid" style="grid-template-columns:repeat(' + cols + ',1ch)" aria-hidden="true">';
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        var cell = grid[y][x];
        var style = "";
        if (cell.fg) style += "color:" + cell.fg + ";";
        if (cell.bg) style += "background:" + cell.bg + ";";
        if (cell.bold) style += "font-weight:700;";
        out += '<span style="' + style + '">' + escapeHtml(cell.ch) + "</span>";
      }
    }
    out += "</div>";
    return out;
  }

  /* ---------- live engine cards ---------- */

  function bindText(root, state) {
    $$("[data-bind]", root).forEach(function (el) {
      var key = el.getAttribute("data-bind");
      if (Object.prototype.hasOwnProperty.call(state, key)) {
        var text = String(state[key]);
        if (el.textContent !== text) el.textContent = text;
      }
    });
  }

  function updateArm(root, state) {
    var upper = $('[data-arm="upper"]', root);
    if (!upper) return;
    var fore = $('[data-arm="fore"]', root);
    var elbow = $('[data-arm="elbow"]', root);
    var hand = $('[data-arm="hand"]', root);
    var sx = 42;
    var sy = 56;
    var k = 1.55;
    var ex = sx + Number(state.elbowX) * k;
    var ey = sy + Number(state.elbowY) * k;
    var hx = sx + Number(state.handX) * k;
    var hy = sy + Number(state.handY) * k;
    upper.setAttribute("x1", sx.toFixed(1));
    upper.setAttribute("y1", sy.toFixed(1));
    upper.setAttribute("x2", ex.toFixed(1));
    upper.setAttribute("y2", ey.toFixed(1));
    fore.setAttribute("x1", ex.toFixed(1));
    fore.setAttribute("y1", ey.toFixed(1));
    fore.setAttribute("x2", hx.toFixed(1));
    fore.setAttribute("y2", hy.toFixed(1));
    elbow.setAttribute("cx", ex.toFixed(1));
    elbow.setAttribute("cy", ey.toFixed(1));
    hand.setAttribute("cx", hx.toFixed(1));
    hand.setAttribute("cy", hy.toFixed(1));
  }

  function updateBodies(root, state) {
    var a = $('[data-body="a"]', root);
    if (!a) return;
    var b = $('[data-body="b"]', root);
    function place(el, x, y) {
      var cx = 72 + Number(x) * 42;
      var cy = 16 + (20 - Number(y)) * 1.7;
      cy = Math.max(12, Math.min(84, cy));
      el.setAttribute("cx", cx.toFixed(1));
      el.setAttribute("cy", cy.toFixed(1));
    }
    place(a, state.bodyAX, state.bodyAY);
    place(b, state.bodyBX, state.bodyBY);
  }

  function initDemo(root) {
    var engine = window.mgDemo;
    var warn = $("[data-engine-warn]", root);
    var view = $("[data-live-view]", root);
    var backendView = $("[data-backend-view]", root);
    if (typeof engine !== "function") {
      if (warn) warn.hidden = false;
      root.classList.add("is-static");
      return;
    }
    if (warn) warn.hidden = true;

    var state;
    try {
      state = JSON.parse(engine("init"));
    } catch (err) {
      if (warn) warn.hidden = false;
      return;
    }

    var auto = true;
    var mode = "svg";
    var held = 0;
    var timed = 0;
    var lastSvg = "";
    var frameCount = 0;
    var autoBtn = $('[data-action="auto"]', root);
    var backendPre = $("pre", backendView || document.createElement("div"));
    var raf = 0;
    var lastTime = 0;
    var acc = 0;

    function currentDir() {
      if (held !== 0) return held;
      if (timed > 0) return timed;
      if (!auto) return 0;
      var center = Number(state.paddle) + 16;
      if (Number(state.ballX) > center + 2) return 1;
      if (Number(state.ballX) < center - 2) return -1;
      return 0;
    }

    function draw() {
      bindText(root, state);
      updateArm(root, state);
      updateBodies(root, state);
      if (view && mode === "svg") {
        var svg = engine("view:svg");
        if (svg && svg !== lastSvg) {
          view.innerHTML = svg;
          lastSvg = svg;
        }
      }
      if (backendView) {
        frameCount++;
        if (frameCount % 6 === 0 || frameCount === 1) {
          if (mode === "record") {
            if (backendPre) backendPre.textContent = engine("view:record");
          } else if (mode === "tty") {
            backendView.innerHTML = renderAnsi(engine("view:tty"), 12, 20);
          }
        }
      }
      var reloadBtns = $$('[data-action="reload"]', root);
      reloadBtns.forEach(function (btn) {
        btn.classList.toggle("is-busy", false);
      });
    }

    function advance() {
      var dir = currentDir();
      state = JSON.parse(engine("step:" + dir));
    }

    function loop(now) {
      if (!lastTime) lastTime = now;
      var delta = Math.min(now - lastTime, 90);
      lastTime = now;
      acc += delta;
      var steps = 0;
      while (acc >= 1000 / 60 && steps < 3) {
        acc -= 1000 / 60;
        advance();
        steps++;
      }
      if (steps > 0) draw();
      raf = window.requestAnimationFrame(loop);
    }

    function startLoop() {
      if (raf || reduceMotion.matches) return;
      lastTime = 0;
      acc = 0;
      raf = window.requestAnimationFrame(loop);
    }
    function stopLoop() {
      if (raf) window.cancelAnimationFrame(raf);
      raf = 0;
    }

    function stepOnce(dir) {
      state = JSON.parse(engine("step:" + dir));
      draw();
    }

    function holdDir(dir, on) {
      if (on) held = dir;
      else if (held === dir) held = 0;
      if (on && reduceMotion.matches) stepOnce(dir);
    }
    function pulseDir(dir) {
      timed = dir;
      state = JSON.parse(engine("step:" + dir));
      draw();
      window.setTimeout(function () {
        if (timed === dir) timed = 0;
      }, 320);
    }

    $$("[data-dir]", root).forEach(function (btn) {
      var dir = parseInt(btn.getAttribute("data-dir"), 10) === -1 ? -1 : 1;
      btn.addEventListener("pointerdown", function (event) {
        event.preventDefault();
        try { btn.setPointerCapture(event.pointerId); } catch (err) {}
        btn.classList.add("is-down");
        holdDir(dir, true);
      });
      var release = function () {
        btn.classList.remove("is-down");
        holdDir(dir, false);
      };
      btn.addEventListener("pointerup", release);
      btn.addEventListener("pointercancel", release);
      btn.addEventListener("lostpointercapture", release);
      btn.addEventListener("keydown", function (event) {
        if (event.key === "Enter" || event.key === " ") {
          event.preventDefault();
          btn.classList.add("is-down");
          holdDir(dir, true);
        }
      });
      btn.addEventListener("keyup", function (event) {
        if (event.key === "Enter" || event.key === " ") {
          btn.classList.remove("is-down");
          holdDir(dir, false);
        }
      });
      btn.addEventListener("click", function (event) {
        if (event.detail === 0) pulseDir(dir);
      });
    });

    root.addEventListener("keydown", function (event) {
      if (event.key === "ArrowLeft") {
        event.preventDefault();
        holdDir(-1, true);
      } else if (event.key === "ArrowRight") {
        event.preventDefault();
        holdDir(1, true);
      }
    });
    root.addEventListener("keyup", function (event) {
      if (event.key === "ArrowLeft") holdDir(-1, false);
      if (event.key === "ArrowRight") holdDir(1, false);
    });
    root.addEventListener("blur", function () {
      held = 0;
    });

    $$('[data-action="reload"]', root).forEach(function (btn) {
      btn.addEventListener("click", function () {
        state = JSON.parse(engine("reload"));
        draw();
        var card = root.querySelector("[data-asset-card]") || btn;
        card.classList.remove("asset-burst");
        void card.offsetWidth;
        card.classList.add("asset-burst");
      });
    });

    if (autoBtn) {
      autoBtn.addEventListener("click", function () {
        auto = !auto;
        autoBtn.setAttribute("aria-pressed", auto ? "true" : "false");
        var label = $("[data-auto-label]", autoBtn);
        if (label) {
          label.textContent = auto
            ? (lang === "zh" ? "自动操控：开" : "Auto play: on")
            : (lang === "zh" ? "自动操控：关" : "Auto play: off");
        }
      });
    }

    $$("[data-backend-tab]", root).forEach(function (tab) {
      tab.addEventListener("click", function () {
        mode = tab.getAttribute("data-backend-tab");
        $$("[data-backend-tab]", root).forEach(function (t) {
          t.setAttribute("aria-selected", t === tab ? "true" : "false");
        });
        if (backendView) {
          if (mode === "tty") {
            backendView.innerHTML = renderAnsi(engine("view:tty"), 12, 20);
          } else if (mode === "record") {
            backendView.innerHTML = "";
            var pre = document.createElement("pre");
            pre.textContent = engine("view:record");
            backendView.appendChild(pre);
            backendPre = pre;
          }
        }
      });
    });

    draw();
    startLoop();

    document.addEventListener("visibilitychange", function () {
      if (document.hidden) stopLoop();
      else startLoop();
    });

    // If reduced motion is turned on while the page is open, stop the loop.
    if (reduceMotion.addEventListener) {
      reduceMotion.addEventListener("change", function () {
        if (reduceMotion.matches) stopLoop();
        else startLoop();
      });
    }
  }

  /* ---------- boot ---------- */

  function setupStats() {
    var stats = window.MOONGAME_STATS;
    if (!stats) return;
    $$("[data-stat]").forEach(function (el) {
      var key = el.getAttribute("data-stat");
      if (Object.prototype.hasOwnProperty.call(stats, key)) {
        el.textContent = String(stats[key]);
      }
    });
  }

  function bootSite() {
    applyLang(lang);
    applyTheme();

    var themeTabs = $$("[data-theme-opt]");
    themeTabs.forEach(function (btn) {
      btn.addEventListener("click", function () {
        setTheme(btn.getAttribute("data-theme-opt"), true);
      });
    });
    var langTabs = $$("[data-lang-opt]");
    langTabs.forEach(function (btn) {
      btn.addEventListener("click", function () {
        setLang(btn.getAttribute("data-lang-opt"), true);
        if (theme === "scheduled") updateTzStatus();
      });
    });
    var langToggle = $("#lang-toggle");
    if (langToggle) {
      langToggle.addEventListener("click", function () {
        setLang(lang === "zh" ? "en" : "zh", true);
      });
    }
    var tzInput = $("#tz-input");
    if (tzInput) {
      tzInput.value = zone;
      tzInput.addEventListener("input", function () {
        var value = tzInput.value.trim();
        if (isValidZone(value)) {
          zone = value;
          store.set("mg-tz", zone);
          tzInput.classList.remove("is-invalid");
          applyTheme();
        } else {
          tzInput.classList.add("is-invalid");
          updateTzStatus(false);
        }
      });
    }
    var settingsBtn = $("#settings-toggle");
    if (settingsBtn) {
      settingsBtn.addEventListener("click", function () {
        var drawer = $("#settings-drawer");
        setDrawer(!(drawer && drawer.classList.contains("is-open")));
      });
    }
    var closeBtn = $("#drawer-close");
    if (closeBtn) closeBtn.addEventListener("click", function () { setDrawer(false); });
    var drawer = $("#settings-drawer");
    if (drawer) {
      drawer.addEventListener("click", function (event) {
        if (event.target === drawer) setDrawer(false);
      });
    }
    document.addEventListener("keydown", function (event) {
      if (event.key === "Escape") {
        var open = $("#settings-drawer.is-open");
        if (open) setDrawer(false);
      }
    });

    window.addEventListener("scroll", onScroll, { passive: true });
    onScroll();
    var strata = $$("details.stratum");
    strata.forEach(function (item, index) {
      if (index === 0) item.open = true;
    });

    setupStats();
    setupReveal();
    setupToc();
    setupCopy();
    guardSelection();
    $$("[data-demo]").forEach(initDemo);
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", bootSite);
  } else {
    bootSite();
  }
})();
