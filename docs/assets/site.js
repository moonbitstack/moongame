/* moongame documentation site: paper settings, language, floating scroll thumb,
   guards, reveal, the eight-sheet stack and the living engine cards. */
(function () {
  "use strict";

  var doc = document.documentElement;
  var $ = function (sel, scope) { return (scope || document).querySelector(sel); };
  var $$ = function (sel, scope) { return Array.prototype.slice.call((scope || document).querySelectorAll(sel)); };
  var store = {
    get: function (key) {
      try { return window.sessionStorage.getItem(key); } catch (err) { return null; }
    },
    set: function (key, value) {
      try { window.sessionStorage.setItem(key, value); } catch (err) { /* session-only preference */ }
    }
  };
  var boot = window.__mgBoot || { theme: "system", tz: "", lang: "en" };
  var reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
  var systemDark = window.matchMedia("(prefers-color-scheme: dark)");

  function pad2(n) { return (n < 10 ? "0" : "") + n; }

  /* ---------- language ---------- */

  var lang = boot.lang === "zh" ? "zh" : "en";
  var langHooks = [];

  function applyLang(next) {
    lang = next === "zh" ? "zh" : "en";
    doc.setAttribute("lang", lang === "zh" ? "zh-CN" : "en");
    doc.setAttribute("data-lang", lang);
    $$("[data-zh]").forEach(function (el) {
      if (!el.hasAttribute("data-en")) el.setAttribute("data-en", el.textContent);
      el.textContent = lang === "zh" ? el.getAttribute("data-zh") : el.getAttribute("data-en");
    });
    $$("[data-zh-html]").forEach(function (el) {
      if (!el.hasAttribute("data-en-html")) el.setAttribute("data-en-html", el.innerHTML);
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
    langHooks.forEach(function (fn) { fn(); });
  }

  function setLang(next, remember) {
    applyLang(next);
    if (remember) store.set("mg-lang", lang);
  }

  /* ---------- theme & time zone ---------- */

  var themes = ["system", "light", "dark", "scheduled"];
  var theme = boot.theme || store.get("mg-theme") || "system";
  if (themes.indexOf(theme) < 0) theme = "system";
  var zone = store.get("mg-tz") || boot.tz || browserZone();
  if (!isValidZone(zone)) zone = browserZone();

  function isValidZone(name) {
    if (!name) return false;
    try {
      new Intl.DateTimeFormat("en-GB", { timeZone: name }).format(new Date());
      return true;
    } catch (err) {
      return false;
    }
  }

  function browserZone() {
    try { return Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC"; } catch (err) { return "UTC"; }
  }

  function zoneClock(name) {
    try {
      var parts = new Intl.DateTimeFormat("en-GB", {
        timeZone: name, hour: "2-digit", minute: "2-digit", hourCycle: "h23"
      }).formatToParts(new Date());
      var out = { hour: 12, minute: 0, text: "12:00" };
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
      var hour = zoneClock(zone).hour;
      return hour >= 7 && hour < 19 ? "light" : "dark";
    }
    return systemDark.matches ? "dark" : "light";
  }

  function updateZoneStatus(invalid) {
    var hint = $("#tz-status");
    if (!hint) return;
    if (invalid === true) {
      hint.textContent = lang === "zh"
        ? "无法识别这个 IANA 时区；试试 Asia/Shanghai 或 Europe/Berlin。"
        : "Not a known IANA time zone. Try Asia/Shanghai or Europe/Berlin.";
      return;
    }
    var clock = zoneClock(zone);
    var phase = "";
    if (theme === "scheduled") {
      phase = clock.hour >= 7 && clock.hour < 19
        ? (lang === "zh" ? " · 白天纸面 07:00–19:00" : " · daylight sheet 07:00–19:00")
        : (lang === "zh" ? " · 夜色纸面 19:00–07:00" : " · night sheet 19:00–07:00");
    }
    hint.textContent = (lang === "zh" ? "时区 " : "Zone ") + zone + " · " + clock.text + phase;
  }

  function applyTheme() {
    doc.setAttribute("data-theme", resolveTheme());
    $$("[data-theme-opt]").forEach(function (btn) {
      btn.setAttribute("aria-pressed", btn.getAttribute("data-theme-opt") === theme ? "true" : "false");
    });
    updateZoneStatus();
  }

  function setTheme(next, remember) {
    if (themes.indexOf(next) < 0) return;
    theme = next;
    if (remember) store.set("mg-theme", theme);
    applyTheme();
  }

  systemDark.addEventListener("change", function () {
    if (theme === "system") applyTheme();
  });
  window.setInterval(function () {
    if (theme === "scheduled") applyTheme();
    else updateZoneStatus();
  }, 30000);

  /* ---------- settings drawer ---------- */

  function setDrawer(open) {
    var drawer = $("#settings-drawer");
    var veil = $("#drawer-veil");
    var toggle = $("#settings-toggle");
    if (!drawer) return;
    drawer.classList.toggle("is-open", open);
    drawer.setAttribute("aria-hidden", open ? "false" : "true");
    if (veil) veil.classList.toggle("is-open", open);
    if (toggle) toggle.setAttribute("aria-expanded", open ? "true" : "false");
    if (open) {
      var focusable = drawer.querySelector("button, input");
      if (focusable) focusable.focus({ preventScroll: true });
    } else if (toggle) {
      toggle.focus({ preventScroll: true });
    }
  }

  /* ---------- floating scroll thumb ---------- */

  function setupScrollThumb() {
    var rail = $(".scroll-rail");
    var thumb = $(".scroll-thumb");
    if (!rail || !thumb) return;
    var dragging = false;
    var grabOffset = 0;
    var railH = 0;
    var thumbH = 0;
    var maxScroll = 0;

    function metrics() {
      railH = rail.clientHeight || window.innerHeight;
      maxScroll = Math.max(1, doc.scrollHeight - window.innerHeight);
      thumbH = Math.max(46, Math.round((window.innerHeight / Math.max(window.innerHeight, doc.scrollHeight)) * railH));
      thumbH = Math.min(thumbH, railH - 24);
      rail.style.setProperty("--sb-h", thumbH + "px");
      place();
    }

    function place() {
      var y = maxScroll > 0 ? window.scrollY / maxScroll : 0;
      var top = dragging ? Math.max(0, Math.min(railH - thumbH, y)) : Math.round(y * (railH - thumbH));
      rail.style.setProperty("--sb-top", top + "px");
      var visible = dragging || window.scrollY > 8;
      rail.classList.toggle("is-visible", visible);
    }

    window.addEventListener("scroll", place, { passive: true });
    window.addEventListener("resize", metrics);
    window.setInterval(metrics, 1500);
    metrics();
    requestAnimationFrame(function () {
      requestAnimationFrame(function () {
        var target = $(".rv.in") || $(".hero") || document.body;
        if ("ResizeObserver" in window) new ResizeObserver(metrics).observe(document.body);
      });
    });

    thumb.addEventListener("pointerdown", function (event) {
      event.preventDefault();
      dragging = true;
      rail.classList.add("is-dragging");
      try { thumb.setPointerCapture(event.pointerId); } catch (err) { /* older browsers */ }
      var rect = thumb.getBoundingClientRect();
      grabOffset = event.clientY - rect.top;
      metrics();
    });
    thumb.addEventListener("pointermove", function (event) {
      if (!dragging) return;
      var local = Math.max(0, Math.min(railH - thumbH, event.clientY - grabOffset));
      var y = (local / Math.max(1, railH - thumbH)) * maxScroll;
      window.scrollTo(0, y);
    });
    function endDrag(event) {
      if (!dragging) return;
      dragging = false;
      rail.classList.remove("is-dragging");
      try { thumb.releasePointerCapture(event.pointerId); } catch (err) { /* ignore */ }
      place();
    }
    thumb.addEventListener("pointerup", endDrag);
    thumb.addEventListener("pointercancel", endDrag);
    rail.addEventListener("wheel", function (event) {
      window.scrollBy(0, event.deltaY);
    }, { passive: true });
  }

  /* ---------- selection & drag guards ---------- */

  function isEditable(target) {
    if (!target || !target.tagName) return false;
    var tag = target.tagName.toLowerCase();
    return tag === "input" || tag === "textarea" || tag === "select" || target.isContentEditable;
  }

  function setupGuards() {
    document.addEventListener("dragstart", function (event) {
      var target = event.target;
      if (target && target.closest && target.closest("img, svg, canvas, a")) {
        event.preventDefault();
      }
    });
    document.addEventListener("keydown", function (event) {
      var key = event.key ? event.key.toLowerCase() : "";
      if (key !== "a") return;
      if (!(event.ctrlKey || event.metaKey) || event.altKey) return;
      if (isEditable(event.target)) return;
      var block = event.target && event.target.closest
        ? event.target.closest("pre, code, .selectable")
        : null;
      event.preventDefault();
      if (!block) return;
      var pre = block.closest("pre") || block;
      var range = document.createRange();
      range.selectNodeContents(pre);
      var sel = window.getSelection();
      sel.removeAllRanges();
      sel.addRange(range);
    });
  }

  /* ---------- reveal, toc, api nav ---------- */

  function setupReveal() {
    var items = $$(".rv");
    if (!items.length) return;
    if (!("IntersectionObserver" in window) || reduceMotion.matches) {
      items.forEach(function (el) { el.classList.add("in"); });
      return;
    }
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (entry.isIntersecting) {
          entry.target.classList.add("in");
          io.unobserve(entry.target);
        }
      });
    }, { rootMargin: "0px 0px -6% 0px", threshold: 0.05 });
    items.forEach(function (el) { io.observe(el); });
  }

  function watchSections(links, activeClass) {
    if (!links.length || !("IntersectionObserver" in window)) return;
    var map = {};
    links.forEach(function (a) {
      var id = a.getAttribute("href").slice(1);
      var section = document.getElementById(id);
      if (section) map[id] = a;
    });
    var ids = Object.keys(map);
    if (!ids.length) return;
    var visible = {};
    function refresh() {
      links.forEach(function (a) { a.classList.remove(activeClass); });
      for (var i = 0; i < ids.length; i++) {
        if (visible[ids[i]]) {
          map[ids[i]].classList.add(activeClass);
          return;
        }
      }
    }
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        visible[entry.target.id] = entry.isIntersecting;
      });
      refresh();
    }, { rootMargin: "-14% 0px -70% 0px", threshold: 0 });
    ids.forEach(function (id) { io.observe(document.getElementById(id)); });
  }

  /* ---------- eight-sheet stack ---------- */

  var LAYERS = [
    {
      pkg: "moongame", role: "Facade", anchor: "#pkg-root",
      en: "One import for the whole engine. new_app hands you an empty shell; default_app preloads the core, physics, audio and rollback plugins so the first step already runs a full frame.",
      zh: "整个引擎只需一次导入。new_app 给你一张空纸壳；default_app 预装 core、physics、audio 与 rollback 插件，第一次 step 就能跑完完整一帧。"
    },
    {
      pkg: "moongame/app", role: "Assembly · loop · plugins", anchor: "#pkg-app",
      en: "App owns the scene, assets, clock, physics, mixer and rollback session. Plugins register hooks under unique names, App::step walks Startup to Render, AppConfig::resolve merges records with flat overrides, and GameSession and FramePipeline manage lifetime, commands and audio.",
      zh: "App 拥有场景、资源、时钟、物理、混音与回滚会话。插件以唯一名字登记钩子，App::step 从 Startup 走到 Render，AppConfig::resolve 合并记录与扁平参数，GameSession 与 FramePipeline 管理生命周期、命令队列与音频。"
    },
    {
      pkg: "moongame/scene", role: "Scene graph", anchor: "#pkg-scene",
      en: "SceneGraph stores parent-child links inside the component world. One propagate_transforms pass adds local offsets down every root into cached global positions; a stray entity simply returns None.",
      zh: "SceneGraph 把父子关系写进组件世界。一次 propagate_transforms 从各根节点向下累加局部坐标，缓存成全局位置；不是节点的实体只会安静地返回 None。"
    },
    {
      pkg: "moongame/asset", role: "Assets · hot reload", anchor: "#pkg-asset",
      en: "AssetServer keys bytes by path and bumps a generation on every reload while keeping the same id. WAV and GLB payloads are validated by the audio decoder and glTF loader before they reach the store.",
      zh: "AssetServer 按路径登记字节，每次重载保留 id 并递增代数。WAV 与 GLB 负载在进入资源表之前，会先由音频解码器与 glTF 加载器校验。"
    },
    {
      pkg: "moongame/phys", role: "Physics · circles", anchor: "#pkg-phys",
      en: "add_circle appends a dynamic circle body to the shared 2D physics world and returns its index. Fixed steps integrate gravity, run a BVH broad phase and resolve circle contacts.",
      zh: "add_circle 把一个动态圆体加入共享 2D 物理世界并返回下标。每个定步都会积分重力、经过 BVH 宽相并求解圆形接触。"
    },
    {
      pkg: "moongame/spec", role: "Contracts", anchor: "#pkg-spec",
      en: "The value layer every other package shares: Stage ordering, the Time fixed-step accumulator, AssetHandle and AssetState, Transform2D, PluginRegistry and the open Plugin trait.",
      zh: "所有包共享的值类型层：Stage 的阶段顺序、Time 的定步累加器、AssetHandle 与 AssetState、Transform2D、PluginRegistry，以及开放的 Plugin trait。"
    },
    {
      pkg: "moongame/slice", role: "Playable slice", anchor: "#pkg-slice",
      en: "PaddleArena is a deterministic 160×120 arcade slice with a paddle, a ball and twelve bricks. Snapshot and restore replay state bit for bit, and one logical Frame renders through SVG, Record, TTY and RGBA8888.",
      zh: "PaddleArena 是 160×120 的确定性街机切片：挡板、反弹球与十二块砖。snapshot 与 restore 逐位重放状态，同一份逻辑 Frame 可分别输出为 SVG、Record、TTY 与 RGBA8888。"
    },
    {
      pkg: "moongame/laws", role: "Proof laws", anchor: "#pkg-laws",
      en: "Five laws with preconditions and guarantees: the remainder stays inside the fixed step, stage order strictly rises, reload generations grow, plugin counts never drop, and substeps stay non-negative. Check them with moon prove.",
      zh: "五条带前置与保证的定律：余数不越过定步、阶段顺序严格递增、重载代数增长、插件计数只增不减、子步数非负；可用 moon prove 交给 Z3 检查。"
    }
  ];

  function setupStack() {
    var svg = $(".stack-svg");
    if (!svg) return;
    var tabs = $$(".layer-tab");
    var slabs = $$(".slab", svg);
    var detail = $("#layer-detail");
    var current = 0;

    function renderDetail() {
      if (!detail) return;
      var layer = LAYERS[current];
      if (!layer) return;
      var role = $(".ld-role", detail);
      var name = $(".ld-name", detail);
      var desc = $(".ld-desc", detail);
      var link = $(".ld-link", detail);
      if (name) name.textContent = layer.pkg;
      if (role) role.textContent = layer.role;
      if (desc) desc.textContent = lang === "zh" ? layer.zh : layer.en;
      if (link) link.setAttribute("href", "api.html" + layer.anchor);
    }

    function select(index) {
      current = Math.max(0, Math.min(LAYERS.length - 1, index));
      tabs.forEach(function (tab, i) {
        tab.setAttribute("aria-selected", i === current ? "true" : "false");
      });
      slabs.forEach(function (slab, i) {
        var on = i === current;
        slab.classList.toggle("is-active", on);
        slab.setAttribute("aria-pressed", on ? "true" : "false");
      });
      svg.classList.add("has-active");
      renderDetail();
    }

    tabs.forEach(function (tab, i) {
      tab.addEventListener("click", function () { select(i); });
      tab.addEventListener("mouseenter", function () {
        if (window.matchMedia("(hover: hover)").matches) select(i);
      });
    });
    slabs.forEach(function (slab, i) {
      slab.setAttribute("tabindex", "0");
      slab.setAttribute("role", "button");
      slab.addEventListener("click", function () { select(i); });
      slab.addEventListener("keydown", function (event) {
        if (event.key === "Enter" || event.key === " ") {
          event.preventDefault();
          select(i);
        }
      });
    });
    langHooks.push(renderDetail);
    select(0);
  }

  /* ---------- living engine card ---------- */

  function fmt(v) { return String(v); }

  function renderAnsi(src, rows, cols) {
    var grid = [];
    for (var r = 0; r < rows; r++) {
      var row = [];
      for (var c = 0; c < cols; c++) row.push({ ch: " ", fg: null, bg: null, bold: false });
      grid.push(row);
    }
    var cr = 0, cc = 0, fg = null, bg = null, bold = false;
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
            if (v === 0) { fg = null; bg = null; bold = false; }
            else if (v === 1) { bold = true; }
            else if (v === 38 && ps[k] === 2) { fg = "rgb(" + ps[k + 1] + "," + ps[k + 2] + "," + ps[k + 3] + ")"; k += 4; }
            else if (v === 48 && ps[k] === 2) { bg = "rgb(" + ps[k + 1] + "," + ps[k + 2] + "," + ps[k + 3] + ")"; k += 4; }
            else if (v === 39) { fg = null; }
            else if (v === 49) { bg = null; }
          }
        }
        continue;
      }
      i++;
      if (ch === "\n") { cr++; cc = 0; continue; }
      if (ch === "\r") { cc = 0; continue; }
      if (cr >= 0 && cr < rows && cc >= 0 && cc < cols) grid[cr][cc] = { ch: ch, fg: fg, bg: bg, bold: bold };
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
        out += '<span style="' + style + '">' + (cell.ch === "&" ? "&amp;" : cell.ch === "<" ? "&lt;" : cell.ch === ">" ? "&gt;" : cell.ch) + "</span>";
      }
    }
    out += "</div>";
    return out;
  }

  function bindText(root, state) {
    $$("[data-bind]", root).forEach(function (el) {
      var key = el.getAttribute("data-bind");
      if (Object.prototype.hasOwnProperty.call(state, key)) {
        var text = fmt(state[key]);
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
    var sx = 38, sy = 64, k = 1.62;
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
      var cx = 72 + Number(x) * 46;
      var cy = 14 + (20 - Number(y)) * 3.85;
      cy = Math.max(13, Math.min(88, cy));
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
    try { state = JSON.parse(engine("init")); } catch (err) {
      if (warn) warn.hidden = false;
      return;
    }

    var auto = true;
    var mode = "none";
    var held = 0;
    var timed = 0;
    var lastSvg = "";
    var frameCount = 0;
    var raf = 0;
    var lastTime = 0;
    var acc = 0;
    var onscreen = true;

    function currentDir() {
      if (held !== 0) return held;
      if (timed > 0) return timed;
      if (!auto) return 0;
      var center = Number(state.paddle) + 16;
      if (Number(state.ballX) > center + 2) return 1;
      if (Number(state.ballX) < center - 2) return -1;
      return 0;
    }

    function drawBackend(force) {
      if (!backendView) return;
      if (mode === "none") return;
      if (!force && frameCount % 5 !== 0) return;
      if (mode === "record") {
        var pre = $("pre", backendView);
        if (!pre || pre.tagName.toLowerCase() !== "pre") {
          backendView.innerHTML = "<pre></pre>";
          pre = $("pre", backendView);
        }
        pre.textContent = engine("view:record");
      } else if (mode === "tty") {
        backendView.innerHTML = renderAnsi(engine("view:tty"), 12, 20);
      }
    }

    function syncOver() {
      var over = state.gameOver === true;
      var card = root.matches && root.matches(".puppet") ? root : $(".puppet", root);
      if (card) card.classList.toggle("is-over", over);
      var layer = $(".puppet-over", root);
      if (layer) layer.setAttribute("aria-hidden", over ? "false" : "true");
      $$("[data-game-state]", root).forEach(function (el) {
        el.textContent = over
          ? (lang === "zh" ? "结束" : "game over")
          : (lang === "zh" ? "进行中" : "playing");
      });
    }

    function draw() {
      if (root.getAttribute("data-demo") === "full" && window.__mgCartActive) return;
      bindText(root, state);
      updateArm(root, state);
      updateBodies(root, state);
      syncOver();
      if (view && mode !== "record" && mode !== "tty") {
        var svg = engine("view:svg");
        if (svg && svg !== lastSvg) {
          view.innerHTML = svg;
          lastSvg = svg;
        }
      }
      frameCount++;
      drawBackend(false);
    }

    function advance() {
      state = JSON.parse(engine("step:" + currentDir()));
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
      if (state.gameOver === true) {
        raf = 0;
        return;
      }
      raf = window.requestAnimationFrame(loop);
    }

    function start() {
      if (raf || reduceMotion.matches || !onscreen || document.hidden) return;
      lastTime = 0;
      acc = 0;
      raf = window.requestAnimationFrame(loop);
    }

    function stop() {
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
      if (on) {
        if (reduceMotion.matches) stepOnce(dir);
        else if (!raf) start();
      }
    }

    function pulseDir(dir) {
      timed = dir;
      state = JSON.parse(engine("step:" + dir));
      draw();
      window.setTimeout(function () { if (timed === dir) timed = 0; }, 300);
    }

    $$("[data-dir]", root).forEach(function (btn) {
      var dir = parseInt(btn.getAttribute("data-dir"), 10) === -1 ? -1 : 1;
      btn.addEventListener("pointerdown", function (event) {
        event.preventDefault();
        try { btn.setPointerCapture(event.pointerId); } catch (err) { /* ignore */ }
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

    var card = root.matches && root.matches(".puppet") ? root : $(".puppet", root);
    if (card) {
      card.addEventListener("keydown", function (event) {
        if (event.key === "ArrowLeft") { event.preventDefault(); holdDir(-1, true); }
        else if (event.key === "ArrowRight") { event.preventDefault(); holdDir(1, true); }
      });
      card.addEventListener("keyup", function (event) {
        if (event.key === "ArrowLeft") holdDir(-1, false);
        if (event.key === "ArrowRight") holdDir(1, false);
      });
      card.addEventListener("blur", function () { held = 0; });
    }

    $$('[data-action="reload"]', root).forEach(function (btn) {
      btn.addEventListener("click", function () {
        state = JSON.parse(engine("reload"));
        draw();
        if (state.gameOver !== true) start();
        var target = btn.closest("[data-demo]") || root;
        var assetCard = $("[data-asset-sec]", target) || target;
        assetCard.classList.remove("pulse-ok");
        void assetCard.offsetWidth;
        assetCard.classList.add("pulse-ok");
      });
    });

    var autoBtn = $('[data-action="auto"]', root);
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
      langHooks.push(function () {
        var label = $("[data-auto-label]", autoBtn);
        if (!label) return;
        label.textContent = auto
          ? (lang === "zh" ? "自动操控：开" : "Auto play: on")
          : (lang === "zh" ? "自动操控：关" : "Auto play: off");
      });
    }

    $$("[data-backend-tab]", root).forEach(function (tab) {
      tab.addEventListener("click", function () {
        mode = tab.getAttribute("data-backend-tab");
        $$("[data-backend-tab]", root).forEach(function (t) {
          t.setAttribute("aria-selected", t === tab ? "true" : "false");
        });
        if (backendView) {
          if (mode === "record") {
            backendView.innerHTML = "<pre></pre>";
            $("pre", backendView).textContent = engine("view:record");
          } else if (mode === "tty") {
            backendView.innerHTML = renderAnsi(engine("view:tty"), 12, 20);
          }
        }
      });
    });

    langHooks.push(function () {
      if (!state) return;
      bindText(root, state);
      syncOver();
    });

    draw();
    start();

    document.addEventListener("visibilitychange", function () {
      if (document.hidden) stop();
      else start();
    });
    if (reduceMotion.addEventListener) {
      reduceMotion.addEventListener("change", function () {
        if (reduceMotion.matches) stop();
        else start();
      });
    }
    if ("IntersectionObserver" in window) {
      new IntersectionObserver(function (entries) {
        entries.forEach(function (entry) {
          onscreen = entry.isIntersecting;
          if (onscreen) start();
          else stop();
        });
      }, { rootMargin: "120px 0px" }).observe(root);
    }
  }

  /* ---------- gentle depth on the stage banks ---------- */

  function setupParallax() {
    var layers = $$("[data-depth]");
    if (!layers.length || reduceMotion.matches) return;
    var mx = 0, my = 0, ticking = false;
    function apply() {
      ticking = false;
      var sy = Math.min(window.scrollY, 900);
      layers.forEach(function (el) {
        var d = parseFloat(el.getAttribute("data-depth")) || 0.2;
        var x = mx * d * 16;
        var y = sy * d * 0.11 + my * d * 10;
        el.style.transform = "translate3d(" + x.toFixed(1) + "px," + y.toFixed(1) + "px,0)";
      });
    }
    function request() {
      if (!ticking) {
        ticking = true;
        window.requestAnimationFrame(apply);
      }
    }
    window.addEventListener("scroll", request, { passive: true });
    if (window.matchMedia("(hover: hover)").matches) {
      window.addEventListener("pointermove", function (event) {
        mx = (event.clientX / window.innerWidth - 0.5) * 2;
        my = (event.clientY / window.innerHeight - 0.5) * 2;
        request();
      }, { passive: true });
    }
    request();
  }

  /* ---------- stats ---------- */

  function setupStats() {
    var stats = window.MOONGAME_STATS;
    if (!stats) return;
    $$("[data-stat]").forEach(function (el) {
      var key = el.getAttribute("data-stat");
      if (Object.prototype.hasOwnProperty.call(stats, key)) el.textContent = String(stats[key]);
    });
  }

  /* ---------- boot ---------- */

  function bootSite() {
    applyLang(lang);
    applyTheme();

    $$("[data-theme-opt]").forEach(function (btn) {
      btn.addEventListener("click", function () {
        setTheme(btn.getAttribute("data-theme-opt"), true);
      });
    });
    $$("[data-lang-opt]").forEach(function (btn) {
      btn.addEventListener("click", function () {
        setLang(btn.getAttribute("data-lang-opt"), true);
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
          updateZoneStatus(true);
        }
      });
    }
    var settingsBtn = $("#settings-toggle");
    if (settingsBtn) {
      settingsBtn.addEventListener("click", function () {
        var open = $("#settings-drawer") && $("#settings-drawer").classList.contains("is-open");
        setDrawer(!open);
      });
    }
    var closeBtn = $("#drawer-close");
    if (closeBtn) closeBtn.addEventListener("click", function () { setDrawer(false); });
    var veil = $("#drawer-veil");
    if (veil) veil.addEventListener("click", function () { setDrawer(false); });
    document.addEventListener("keydown", function (event) {
      if (event.key === "Escape" && $("#settings-drawer.is-open")) setDrawer(false);
    });

    setupStats();
    langHooks.push(setupStats);
    setupScrollThumb();
    setupGuards();
    setupReveal();
    setupParallax();
    setupStack();
    watchSections($$(".toc a[href^='#']"), "is-active");
    watchSections($$(".api-nav a[href^='#']"), "is-active");
    $$("[data-demo]").forEach(initDemo);
    setupArcade();
  }

  /* ---------- cardboard arcade: 4 consoles + viewport focus + keyboard ---------- */

  function setupArcade() {
    var engine = window.mgDemo;
    var cards = $$("[data-console]");
    var cartBtns = $$("[data-pick-console]");
    if (typeof engine !== "function") return;
    if (!cards.length && !cartBtns.length) return;

    var LABELS = {
      brick: "01 · Brick Theatre",
      starfold: "02 · Starfold Squadron",
      rabbithop: "03 · Lantern Hop",
      marionette: "04 · Marionette IK"
    };

    var activeUnit = null;
    var lockedUnit = null;
    var units = [];
    var busName = $("#arcade-active-name");

    function updateBus() {
      if (!busName) return;
      if (activeUnit) busName.textContent = LABELS[activeUnit.id] || activeUnit.id;
    }

    function setFocused(unit, lock) {
      activeUnit = unit;
      if (lock) lockedUnit = unit;
      units.forEach(function (u) {
        var on = u === unit;
        u.el.classList.toggle("is-focused", on);
        var fl = $("[data-focus-label]", u.el);
        if (fl) {
          fl.textContent = on
            ? (lang === "zh" ? "键盘已接管" : "KEYBOARD LIVE")
            : (lang === "zh" ? "点击接管" : "CLICK TO PLAY");
        }
      });
      updateBus();
    }

    cards.forEach(function (el) {
      var id = el.getAttribute("data-console");
      var view = $("[data-console-view]", el);
      var overEl = $("[data-console-over]", el);
      var autoBtn = $("[data-auto-btn]", el);
      var unit = {
        id: id,
        el: el,
        view: view,
        overEl: overEl,
        autoBtn: autoBtn,
        auto: true,
        mask: 0,
        lastSvg: "",
        state: null
      };

      function call(op, arg) {
        return engine("game:" + id + ":" + op + (arg !== undefined ? ":" + arg : ""));
      }

      unit.render = function () {
        if (!unit.state) return;
        $$("[data-c-bind]", el).forEach(function (node) {
          var k = node.getAttribute("data-c-bind");
          if (Object.prototype.hasOwnProperty.call(unit.state, k)) {
            node.textContent = String(unit.state[k]);
          }
        });
        el.classList.toggle("is-over", unit.state.gameOver === true);
        if (view) {
          var svg = call("svg");
          if (svg && svg !== unit.lastSvg) {
            view.innerHTML = svg;
            unit.lastSvg = svg;
          }
        }
      };

      unit.step = function () {
        if (!unit.state || unit.state.gameOver === true) return;
        var op = unit.auto && unit.mask === 0 ? "auto" : "step";
        try {
          unit.state = JSON.parse(call(op, unit.mask));
          unit.render();
        } catch (err) { /* keep last frame */ }
      };

      unit.reload = function () {
        try {
          unit.state = JSON.parse(call("reload"));
          unit.render();
        } catch (err) { /* ignore */ }
      };

      unit.setAuto = function (val) {
        unit.auto = val;
        if (autoBtn) autoBtn.setAttribute("aria-pressed", val ? "true" : "false");
      };

      try {
        unit.state = JSON.parse(call("init"));
        unit.render();
      } catch (err) { /* ignore */ }

      el.addEventListener("pointerdown", function () { setFocused(unit, true); });
      el.addEventListener("focusin", function () { setFocused(unit, true); });

      $$("[data-key-bit]", el).forEach(function (btn) {
        var bit = parseInt(btn.getAttribute("data-key-bit"), 10) || 0;
        var down = function (ev) {
          ev.preventDefault();
          ev.stopPropagation();
          setFocused(unit, true);
          unit.setAuto(false);
          unit.mask |= bit;
          btn.classList.add("is-down");
        };
        var up = function () {
          unit.mask &= ~bit;
          btn.classList.remove("is-down");
        };
        btn.addEventListener("pointerdown", down);
        btn.addEventListener("pointerup", up);
        btn.addEventListener("pointercancel", up);
        btn.addEventListener("pointerleave", up);
      });

      $$("[data-console-action]", el).forEach(function (btn) {
        btn.addEventListener("click", function (ev) {
          ev.stopPropagation();
          setFocused(unit, true);
          var act = btn.getAttribute("data-console-action");
          if (act === "auto") unit.setAuto(!unit.auto);
          else if (act === "reload") unit.reload();
        });
      });

      units.push(unit);
    });

    if (units.length) {
      setFocused(units[0], false);
      var lastTs = 0;
      var acc = 0;
      function tickArcade(now) {
        if (!lastTs) lastTs = now;
        acc += Math.min(now - lastTs, 80);
        lastTs = now;
        if (!document.hidden && !reduceMotion.matches) {
          var steps = 0;
          while (acc >= 1000 / 30 && steps < 2) {
            acc -= 1000 / 30;
            units.forEach(function (u) {
              var r = u.el.getBoundingClientRect();
              if (r.bottom > -60 && r.top < window.innerHeight + 60) u.step();
            });
            steps++;
          }
        }
        window.requestAnimationFrame(tickArcade);
      }
      window.requestAnimationFrame(tickArcade);

      window.addEventListener("scroll", function () {
        if (lockedUnit) {
          var lr = lockedUnit.el.getBoundingClientRect();
          if (lr.bottom > window.innerHeight * 0.16 && lr.top < window.innerHeight * 0.84) return;
          lockedUnit = null;
        }
        var mid = window.innerHeight * 0.5;
        var best = null;
        var bestD = Infinity;
        units.forEach(function (u) {
          var r = u.el.getBoundingClientRect();
          if (r.bottom < 40 || r.top > window.innerHeight - 40) return;
          var d = Math.abs((r.top + r.bottom) * 0.5 - mid);
          if (d < bestD) { bestD = d; best = u; }
        });
        if (best && best !== activeUnit) setFocused(best, false);
      }, { passive: true });
    }

    function keyToBit(code) {
      if (code === "ArrowLeft" || code === "KeyA") return 1;
      if (code === "ArrowRight" || code === "KeyD") return 2;
      if (code === "ArrowUp" || code === "KeyW") return 4;
      if (code === "ArrowDown" || code === "KeyS") return 8;
      if (code === "Space") return 16;
      return 0;
    }

    function syncPadVisual(unit) {
      if (!unit) return;
      $$("[data-key-bit]", unit.el).forEach(function (btn) {
        var bit = parseInt(btn.getAttribute("data-key-bit"), 10) || 0;
        btn.classList.toggle("is-down", (unit.mask & bit) !== 0);
      });
    }

    window.addEventListener("keydown", function (ev) {
      if (!activeUnit || isEditable(ev.target) || ev.ctrlKey || ev.metaKey || ev.altKey) return;
      var drawer = $("#settings-drawer");
      if (drawer && drawer.classList.contains("is-open")) return;
      var r = activeUnit.el.getBoundingClientRect();
      if (r.bottom < 20 || r.top > window.innerHeight - 20) return;
      if (ev.code === "KeyR") {
        ev.preventDefault();
        activeUnit.reload();
        return;
      }
      var bit = keyToBit(ev.code);
      if (bit) {
        ev.preventDefault();
        activeUnit.setAuto(false);
        activeUnit.mask |= bit;
        syncPadVisual(activeUnit);
        if (reduceMotion.matches) activeUnit.step();
      }
    });

    window.addEventListener("keyup", function (ev) {
      if (!activeUnit) return;
      var bit = keyToBit(ev.code);
      if (bit) {
        activeUnit.mask &= ~bit;
        syncPadVisual(activeUnit);
      }
    });

    // Showcase cartridge switcher: swap preview inside the live card screen.
    if (cartBtns.length) {
      var showRoot = $('[data-demo="full"]');
      var showView = showRoot && $("[data-live-view]", showRoot);
      var showCard = showRoot && $(".puppet", showRoot);
      var activeCart = "brick";
      var cartMask = 0;
      var cartRaf = 0;
      var cartTimer = 0;

      function stepCart() {
        if (activeCart === "brick") return;
        try {
          var st = JSON.parse(engine("game:" + activeCart + ":step:" + cartMask));
          if (showView) showView.innerHTML = engine("game:" + activeCart + ":svg");
          if (showRoot) {
            $$('[data-bind="tick"]', showRoot).forEach(function (n) { n.textContent = String(st.tick); });
            $$('[data-bind="score"]', showRoot).forEach(function (n) { n.textContent = String(st.score); });
            $$('[data-bind="lives"]', showRoot).forEach(function (n) { n.textContent = String(st.lives); });
            $$('[data-bind="assetGen"]', showRoot).forEach(function (n) { n.textContent = String(st.assetGen); });
          }
          if (showCard) showCard.classList.toggle("is-over", st.gameOver === true);
        } catch (err) { /* ignore */ }
      }

      cartBtns.forEach(function (btn) {
        btn.addEventListener("click", function () {
          activeCart = btn.getAttribute("data-pick-console") || "brick";
          window.__mgCartActive = activeCart !== "brick";
          cartBtns.forEach(function (b) { b.classList.toggle("is-active", b === btn); });
          if (cartTimer) { window.clearInterval(cartTimer); cartTimer = 0; }
          if (activeCart === "brick") return;
          engine("game:" + activeCart + ":init");
          cartTimer = window.setInterval(function () {
            if (activeCart === "brick") return;
            var op = cartMask === 0 ? "auto" : "step:" + cartMask;
            try {
              var st = JSON.parse(engine("game:" + activeCart + ":" + op));
              if (showView) showView.innerHTML = engine("game:" + activeCart + ":svg");
              if (showRoot) {
                $$('[data-bind="tick"]', showRoot).forEach(function (n) { n.textContent = String(st.tick); });
                $$('[data-bind="score"]', showRoot).forEach(function (n) { n.textContent = String(st.score); });
                $$('[data-bind="lives"]', showRoot).forEach(function (n) { n.textContent = String(st.lives); });
              }
              if (showCard) showCard.classList.toggle("is-over", st.gameOver === true);
            } catch (err) { /* ignore */ }
          }, 34);
          void cartRaf;
          stepCart();
        });
      });

      window.addEventListener("keydown", function (ev) {
        if (activeCart === "brick" || isEditable(ev.target)) return;
        if (ev.code === "KeyR") { engine("game:" + activeCart + ":reload"); return; }
        var b = keyToBit(ev.code);
        if (b) { ev.preventDefault(); cartMask |= b; }
      });
      window.addEventListener("keyup", function (ev) {
        if (activeCart === "brick") return;
        var b = keyToBit(ev.code);
        if (b) cartMask &= ~b;
      });
    }
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", bootSite);
  } else {
    bootSite();
  }
})();
