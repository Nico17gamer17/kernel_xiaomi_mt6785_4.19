(function () {
  "use strict";
  var MOD = "/data/adb/modules/begonia_tweaks";
  var T = "sh " + MOD + "/tweaks.sh";
  var NONE = "__none__";
  var state = {}, loaded = false, monitor = null, cpuLast = null, lang = "en", cbId = 0;

  var SLIDERS = ["charge_limit", "charge_resume", "charge_watt", "temp_limit", "temp_resume",
    "color_red", "color_green", "color_blue", "color_saturation", "color_hue",
    "gpu_touch_boost_ms", "headphone_gain", "mic_gain", "cpu_freq_margin", "vibrator_strength",
    "swappiness"];
  var SWITCHES = ["thermal_guard", "bypass_mode", "cpu_saver", "gpu_touch_boost", "gpu_kprofiles_link",
    "cpu_iowait_boost", "sched_bore", "fast_charge", "wakelock_blocker", "color_mode", "dt2w"];
  /* Segmented controls and the setting that each one changes. */
  var SEGS = { kp: "kprofiles_mode", profile: "charge_profile", gpu_level: "gpu_level",
    touch_sensitivity: "touch_sensitivity" };
  /* The vibrator only takes these codes of its regulator. */
  var VIBR = [0, 1, 2, 4, 5, 8, 9, 11, 13];
  var SELECTS = ["cpu_governor", "tcp_congestion", "io_scheduler", "refresh_rate", "cpu_saver_little_max", "cpu_saver_big_max", "gpu_min_clock",
    "gpu_max_clock", "gpu_touch_boost_freq", "gpu_kprofiles_battery_max", "gpu_kprofiles_performance_min"];

  function $(id) { return document.getElementById(id); }
  function all(q, fn) { Array.prototype.forEach.call(document.querySelectorAll(q), fn); }
  function has(k) { return state[k] !== undefined && state[k] !== NONE; }
  function t(key, vars) {
    var s = LANG[lang][key] || LANG.en[key] || key;
    return s.replace(/\{(\w+)\}/g, function (m, k) { return vars && k in vars ? vars[k] : m; });
  }

  /* ---------- shell ---------- */
  function exec(cmd) {
    return new Promise(function (resolve) {
      if (typeof ksu === "undefined" || !ksu.exec) { resolve({ errno: 1, stdout: "", stderr: "" }); return; }
      var name = "bt_cb_" + (++cbId) + "_" + Date.now();
      window[name] = function (errno, stdout, stderr) {
        delete window[name];
        resolve({ errno: errno, stdout: stdout || "", stderr: stderr || "" });
      };
      ksu.exec(cmd, "{}", name);
    });
  }

  var toastTimer;
  function toast(msg) {
    $("toast").textContent = msg;
    $("toast").classList.add("show");
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { $("toast").classList.remove("show"); }, 2600);
  }

  function set(key, value) {
    if (!/^[a-z_]+$/.test(key) || !/^[A-Za-z0-9_.:;-]*$/.test(String(value))) {
      toast(t("fail"));
      return Promise.resolve();
    }
    return exec(T + " set " + key + " '" + value + "'").then(function (r) {
      /* tweaks.sh answers with OK, FAIL or SKIP; the text after it is for the log. */
      var out = r.stdout.trim().split("\n").pop();
      if (out.indexOf("OK") === 0) toast(t(key === "refresh_rate" ? "saved_boot" : "saved"));
      else toast(t(out.indexOf("SKIP") === 0 ? "skip" : "fail"));
      return load();
    });
  }

  function ask(text, yes, fn) {
    var d = $("ask");
    $("ask_text").textContent = text;
    $("ask_yes").textContent = yes;
    $("ask_yes").onclick = function () { d.close(); fn(); };
    $("ask_no").onclick = function () { d.close(); };
    d.showModal();
  }

  /* ---------- formatting ---------- */
  function unit(id, v) {
    v = Number(v);
    switch (id) {
      case "charge_limit": return v >= 100 ? t("no_limit") : v + " %";
      case "charge_resume": return v === 0 ? t("auto") : v + " %";
      case "charge_watt": return v + " W";
      case "cpu_freq_margin": return v + " %";
      case "vibrator_strength": return v >= Number($(id).max) ? t("v_stock") : (v + 1) + " / " + (Number($(id).max) + 1);
      case "temp_limit": return v + " °C";
      case "temp_resume": return v === 0 ? t("auto") : v + " °C";
      case "color_saturation": return v + " %";
      case "color_hue": return (v > 0 ? "+" : "") + v + "°";
      case "gpu_touch_boost_ms": return v + " ms";
      case "headphone_gain": return "+" + v + " dB";
      case "mic_gain": return "+" + v * 6 + " dB";
      default: return String(v);
    }
  }
  function withUnit(v, u) { return v && v !== "unknown" ? v + u : "–"; }

  function chargeText(s) {
    var m = /\((\d+)\D+(\d+)/.exec(s || "") || [], v = { a: m[1], b: m[2] };
    if (/^DISCHARGING/.test(s)) return t("c_discharging");
    if (/^CHARGING/.test(s)) return t("c_charging");
    if (/^BYPASS/.test(s)) return t("c_bypass");
    if (/^CHARGE_LIMIT/.test(s)) return t("c_limit", v);
    if (/^THERMAL/.test(s)) return t("c_heat", v);
    if (/^OVER_VOLTAGE/.test(s)) return t("c_ovp");
    return s || "–";
  }

  /* ---------- controls ---------- */
  function paint(el) {
    var min = Number(el.min), max = Number(el.max);
    el.style.setProperty("--p", (el.value - min) / (max - min) * 100 + "%");
    $("v_" + el.id).textContent = unit(el.id, el.value);
  }

  /* Names, not speeds: governors, TCP algorithms, I/O schedulers. */
  function fillNames(id, list, current) {
    var el = $(id);
    el.textContent = "";
    words((list || "").replace(/[\[\]]/g, "")).forEach(function (v) { el.add(new Option(v, v)); });
    el.value = current;
  }

  function fillSelect(id, values, current, none) {
    var el = $(id), cur = String(current || "0");
    el.textContent = "";
    if (none) el.add(new Option(none, "0"));
    if (values.indexOf(cur) < 0 && cur !== "0") values = values.concat(cur);
    values.forEach(function (v) { el.add(new Option(v + " MHz", v)); });
    el.value = cur;
  }

  function words(s) { return (s || "").trim().split(/\s+/).filter(Boolean); }
  function mhzList(khz) {
    var out = [];
    words(khz).forEach(function (k) {
      var m = String(Math.round(parseInt(k, 10) / 1000));
      if (m !== "NaN" && m !== "0" && out.indexOf(m) < 0) out.push(m);
    });
    return out.sort(function (a, b) { return b - a; });
  }

  function markMissing() {
    all("[data-need]", function (el) {
      var gone = loaded && !el.dataset.need.split(" ").some(has);
      var note = el.querySelector(":scope > .need");
      el.classList.toggle("missing", gone);
      if (el.classList.contains("card")) {
        if (gone && !note) {
          note = document.createElement("p");
          note.className = "hint need";
          el.appendChild(note);
        }
        if (note) { note.hidden = !gone; note.textContent = t("need"); }
      }
    });
    all("[data-need] :is(input, select, .seg button, .btn)", function (el) {
      el.disabled = !!el.closest(".missing");
    });
  }

  /* ---------- reading ---------- */
  function parse(text) {
    var o = {};
    text.split("\n").forEach(function (line) {
      var i = line.indexOf("=");
      if (i > 0) o[line.slice(0, i)] = line.slice(i + 1).trim();
    });
    return o;
  }

  function load() {
    return exec(T + " dump").then(function (r) {
      var fresh = parse(r.stdout);
      if (!("kprofiles_mode" in fresh)) { toast(t("read_error")); return; }
      state = fresh;
      loaded = true;
      render();
    });
  }

  function loadStats() {
    return exec(T + " stats").then(function (r) {
      /* key=value lines, then the sections --mon, --cpu and --mem */
      var parts = r.stdout.split(/^--(\w+)$/m), fresh = parse(parts[0]), sec = {}, i;
      if (parts.length < 2) return;
      for (i = 1; i < parts.length; i += 2) sec[parts[i]] = parts[i + 1].trim();
      Object.keys(fresh).forEach(function (k) { state[k] = fresh[k]; });
      monitor = sec.mon || "";
      renderStats();
      renderLoad(sec.cpu || "");
      renderMemory(sec.mem || "");
    });
  }

  function loadLog() {
    return exec("cat /data/adb/begonia_tweaks.log 2>/dev/null").then(function (r) {
      $("a_log").textContent = r.stdout.trim() || t("bootlog_none");
    });
  }

  /* What must not be blocked: calls, alarms and the locks of Android itself. */
  var KEEP = /^(PowerManager|alarm|eventpoll|epoll|autosleep|ccci|md\d|radio|ril)/i;

  function loadWakelocks() {
    if (!has("wakelock_blocker")) return Promise.resolve();
    return exec("cat /proc/wakeup_sources").then(function (r) {
      var time = {}, blocked = (state.wakelock_list || "").split(";").filter(Boolean);
      r.stdout.split("\n").slice(1).forEach(function (line) {
        var c = line.split(/\t+/), name = c[0].trim(), ms = parseInt(c[6], 10);
        if (ms >= 1000 && /^[A-Za-z0-9_.:-]+$/.test(name) && !KEEP.test(name))
          time[name] = (time[name] || 0) + ms;
      });
      var names = Object.keys(time).sort(function (a, b) { return time[b] - time[a]; }).slice(0, 8);
      blocked.forEach(function (n) { if (names.indexOf(n) < 0) names.push(n); });
      var box = $("wl_list");
      box.textContent = "";
      if (!names.length) box.appendChild(hint(t("wl_none")));
      names.forEach(function (n) {
        var row = document.createElement("label"), text = document.createElement("span");
        var sub = document.createElement("small"), sw = document.createElement("span"), input = document.createElement("input");
        row.className = "row"; sw.className = "switch"; input.type = "checkbox";
        text.textContent = n;
        sub.textContent = time[n] ? duration(time[n] / 1000) : "–";
        text.appendChild(sub);
        input.checked = blocked.indexOf(n) >= 0;
        input.addEventListener("change", function () {
          blocked = blocked.filter(function (x) { return x !== n; });
          if (input.checked) blocked.push(n);
          set("wakelock_list", blocked.join(";"));
        });
        sw.appendChild(input);
        sw.appendChild(document.createElement("i"));
        row.appendChild(text);
        row.appendChild(sw);
        box.appendChild(row);
      });
    });
  }

  /* ---------- drawing ---------- */
  function duration(s) {
    var d = Math.floor(s / 86400), h = Math.floor(s / 3600) % 24, m = Math.floor(s / 60) % 60;
    if (d) return d + " d " + h + " h";
    if (h) return h + " h " + m + " min";
    return m ? m + " min" : Math.floor(s) + " s";
  }

  /* The load is the difference between two readings of /proc/stat. */
  function renderLoad(text) {
    var now = {}, box = $("cores"), i;
    text.split("\n").forEach(function (line) {
      var c = words(line), n = c.slice(1, 9).map(Number);
      now[c[0]] = { idle: n[3] + n[4], all: n.reduce(function (a, b) { return a + b; }, 0) };
    });
    function load(name) {
      var a = cpuLast && cpuLast[name], b = now[name];
      return a && b && b.all > a.all ? Math.round(100 - (b.idle - a.idle) / (b.all - a.all) * 100) : null;
    }
    var total = load("cpu"), said = [];
    if (total !== null) $("s_load").textContent = total + " %";
    if (!box.firstChild) for (i = 0; i < 8; i++) {
      var col = document.createElement("div"), track = document.createElement("span");
      track.appendChild(document.createElement("i"));
      col.appendChild(track);
      col.appendChild(document.createTextNode(i));
      box.appendChild(col);
    }
    for (i = 0; i < 8; i++) {
      var v = load("cpu" + i);
      box.children[i].querySelector("i").style.height = (v || 0) + "%";
      said.push(i + ": " + (v || 0) + " %");
    }
    box.setAttribute("aria-label", t("load_of") + ". " + said.join(", "));
    cpuLast = now;
  }

  function renderMemory(text) {
    var m = {};
    text.split("\n").forEach(function (line) {
      var c = words(line);
      if (c.length > 1) m[c[0].replace(":", "")] = Number(c[1]) / 1048576;
    });
    function show(id, total, free) {
      $("s_" + id).textContent = total ? (total - free).toFixed(1) + " / " + total.toFixed(1) + " GB" : "–";
      $("b_" + id).style.width = total ? (total - free) / total * 100 + "%" : 0;
    }
    show("ram", m.MemTotal, m.MemAvailable);
    show("swap", m.SwapTotal, m.SwapFree);
  }

  var KP = ["off", "battery", "balanced", "performance"];

  function meter(id, khz, table) {
    var top = mhzList(table)[0], mhz = Math.round(parseInt(khz, 10) / 1000);
    $("s_" + id).textContent = mhz ? mhz + " MHz" : "–";
    $("b_" + id).style.width = mhz && top ? Math.min(100, mhz / top * 100) + "%" : 0;
  }

  function renderStats() {
    var s = state;
    $("s_soc").textContent = withUnit(s.bat_soc, " %");
    $("b_soc").style.width = (parseInt(s.bat_soc, 10) || 0) + "%";
    $("s_chg").textContent = chargeText(s.chg_status);
    $("s_temp").textContent = withUnit(s.bat_temp, " °C");
    $("s_cur").textContent = withUnit(s.bat_current, " mA");
    $("s_volt").textContent = withUnit(s.bat_voltage, " mV");
    // "unknown" until the gauge has measured the battery
    $("s_health").textContent = s.bat_health > 0 ? Math.round(s.bat_health) + " %" : "–";
    $("s_cycles").textContent = withUnit(s.bat_cycles, "");
    $("s_full").textContent = s.bat_full > 0 ? s.bat_full + " mAh" : "";
    meter("cpu0", s.cpu_cur0, s.cpufreq_policy0);
    meter("cpu6", s.cpu_cur6, s.cpufreq_policy6);
    var busy = parseInt(s.gpu_busy, 10), watt = Math.abs(s.bat_current * s.bat_voltage) / 1e6;
    $("s_gpubusy").textContent = isNaN(busy) ? "–" : busy + " %";
    $("s_gpu").textContent = withUnit(s.gpu_clock, " MHz");
    $("b_gpu").style.width = (busy || 0) + "%";
    $("s_watt").textContent = watt ? watt.toFixed(1) + " W" : "–";
    $("s_cputemp").textContent = s.cpu_temp ? Math.round(s.cpu_temp / 1000) + " °C" : "";
    $("s_up").textContent = s.uptime ? duration(parseFloat(s.uptime)) : "–";
    $("s_kp").textContent = KP[s.kprofiles_mode] ? t(KP[s.kprofiles_mode]) : "–";
    $("s_hz").textContent = s.vsync ? Math.round(parseFloat(s.vsync)) + " Hz" : "–";
    renderMonitor();
  }

  function renderMonitor() {
    var box = $("s_mon"), m = monitor, rows = [], x;
    box.textContent = "";
    if (m === null) { box.textContent = "–"; return; }
    if (!m || m === "starting") { box.appendChild(hint(t(m ? "d_starting" : "d_none"))); return; }
    if (/^charger connected/.test(m)) box.appendChild(hint(t("d_plugged")));
    if ((x = /since unplug: (\S+), (\d+)% -> (\d+)%/.exec(m)))
      rows.push([t("d_total"), x[1], x[2] + " → " + x[3] + " %"]);
    if ((x = /screen on: +(\S+), -(\d+)% \((\S+)%\/h\)/.exec(m)))
      rows.push([t("d_on"), x[1], "−" + x[2] + " %", x[3] + " %/h"]);
    if ((x = /screen off: +(\S+), -(\d+)% \((\S+)%\/h\)/.exec(m)))
      rows.push([t("d_off"), x[1], "−" + x[2] + " %", x[3] + " %/h"]);
    if ((x = /, deep sleep (\d+)%/.exec(m))) rows.push([t("d_sleep"), x[1] + " %"]);
    if ((x = /deep sleep since boot: (\d+)%/.exec(m))) rows.push([t("d_sleep_boot"), x[1] + " %"]);
    var table = document.createElement("table");
    table.className = "drain";
    rows.forEach(function (r) {
      var tr = table.insertRow(), th = document.createElement("th");
      th.scope = "row"; th.textContent = r[0];
      tr.appendChild(th);
      r.slice(1).forEach(function (c, i, a) {
        var td = tr.insertCell();
        td.textContent = c;
        if (i === a.length - 1) td.colSpan = 4 - a.length;
      });
    });
    box.appendChild(table);
  }
  function hint(text) {
    var p = document.createElement("p");
    p.className = "hint first";
    p.textContent = text;
    return p;
  }

  function render() {
    var s = state;
    renderStats();
    // The strength goes by steps, not by the codes of the regulator.
    var codes = VIBR.filter(function (c) { return c <= (parseInt(s.vibrator_max, 10) || 13); });
    $("vibrator_strength").max = codes.length - 1;
    SLIDERS.forEach(function (id) {
      if (has(id) && Number(s[id]) < Number($(id).min)) $(id).min = s[id];
      if (has(id)) $(id).value = id === "vibrator_strength" ? Math.max(0, codes.indexOf(Number(s[id]))) : s[id];
      paint($(id));
    });
    /* fast_charge gives the watts and color_mode 2 for the vivid colors. */
    SWITCHES.forEach(function (id) {
      if (has(id)) $(id).checked = id === "color_mode" ? s[id] === "2" : Number(s[id]) > 0;
    });
    Object.keys(SEGS).forEach(function (id) {
      all("#" + id + " button", function (b) { mark(b, b.dataset.v === s[SEGS[id]]); });
    });

    var lamp = Number(s.torch);
    all("#torch button", function (b, i) { mark(b, has("torch") && i === (lamp ? 1 + Math.floor((lamp - 1) * 3 / 255) : 0)); });

    // CPU
    fillNames("cpu_governor", (s.cpu_governors || "").replace("userspace", ""), s.cpu_governor);
    fillNames("tcp_congestion", s.tcp_available, s.tcp_congestion);
    fillNames("io_scheduler", s.io_schedulers, s.io_scheduler);
    $("kp_hint").textContent = has("kprofiles_mode") && KP[s.kprofiles_mode] ? t("kp" + s.kprofiles_mode) : "";
    fillSelect("cpu_saver_little_max", mhzList(s.cpufreq_policy0), has("cpu_saver_little_max") ? s.cpu_saver_little_max : 0, t("no_cap"));
    fillSelect("cpu_saver_big_max", mhzList(s.cpufreq_policy6), has("cpu_saver_big_max") ? s.cpu_saver_big_max : 0, t("no_cap"));

    // GPU. The nodes report the combined limit, so show what the user saved.
    var g = words(s.gpu_freq_table), min = s.saved_gpu_min_clock, max = s.saved_gpu_max_clock;
    fillSelect("gpu_min_clock", g.slice(0, -1), min === g[g.length - 1] ? 0 : min, t("no_min"));
    fillSelect("gpu_max_clock", g.slice(1), max === g[0] ? 0 : max, t("no_cap"));
    if (has("gpu_touch_boost_freq")) fillSelect("gpu_touch_boost_freq", g, s.gpu_touch_boost_freq);
    fillSelect("gpu_kprofiles_battery_max", g, has("gpu_kprofiles_battery_max") ? s.gpu_kprofiles_battery_max : 0, t("no_cap"));
    fillSelect("gpu_kprofiles_performance_min", g, has("gpu_kprofiles_performance_min") ? s.gpu_kprofiles_performance_min : 0, t("no_min"));

    // Battery
    $("prof_hint").textContent = /^(health|normal|fast|custom)$/.test(s.charge_profile) ? t("prof_" + s.charge_profile) : "";

    // Display
    var rate = $("refresh_rate");
    rate.textContent = "";
    for (var hz = 60; hz <= 70; hz++) rate.add(new Option(hz + " Hz", hz));
    rate.value = String(parseInt(s.refresh_saved, 10) || 60);
    $("oc_hint").textContent = s.display_oc_module !== "1" ? t("oc_missing")
      : s.vsync ? t("oc_ok", { hz: Math.round(parseFloat(s.vsync)) }) : t("oc_ok_unknown");

    $("a_mod").textContent = s.module_version ? "Begonia Tweaks v" + s.module_version : "–";
    $("a_kernel").textContent = s.kernel || "–";
    markMissing();
  }

  function mark(b, on) {
    b.classList.toggle("on", on);
    b.setAttribute("aria-pressed", on);
  }

  /* ---------- language ---------- */
  function setLang(l) {
    lang = LANG[l] ? l : "en";
    document.documentElement.lang = lang;
    $("lang").value = lang;
    all("[data-i18n]", function (el) { el.textContent = t(el.dataset.i18n); });
    all("[data-i18n-aria]", function (el) { el.setAttribute("aria-label", t(el.dataset.i18nAria)); });
    all(".info", function (el) { el.setAttribute("aria-label", t("more_info")); });
    if (loaded) render(); else renderStats();
  }
  function savedLang() {
    try { return localStorage.getItem("begonia_tweaks_lang"); } catch (e) { return null; }
  }
  $("lang").addEventListener("change", function () {
    setLang(this.value);
    try { localStorage.setItem("begonia_tweaks_lang", this.value); } catch (e) { /* only for this visit */ }
    if (!$("view-about").hidden) loadLog();
    loadWakelocks();
  });

  /* ---------- wiring ---------- */
  all(".info", function (b) {
    b.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="10"/><path d="M12 11v6M12 7v.1"/></svg>';
    b.setAttribute("aria-expanded", "false");
    b.setAttribute("aria-controls", b.dataset.info);
    b.addEventListener("click", function () {
      var p = $(b.dataset.info);
      p.hidden = !p.hidden;
      b.setAttribute("aria-expanded", !p.hidden);
    });
  });

  $("tabs").addEventListener("click", function (e) {
    var b = e.target.closest("button");
    if (!b) return;
    all("#tabs button", function (x) { mark(x, x === b); });
    all(".tab", function (x) { x.classList.toggle("on", x.id === "tab-" + b.dataset.tab); });
    if (b.dataset.tab === "battery") loadWakelocks();
  });
  $("dock").addEventListener("click", function (e) {
    var b = e.target.closest("button");
    if (!b) return;
    all("#dock button", function (x) { mark(x, x === b); });
    all(".view", function (x) { x.hidden = x.id !== "view-" + b.dataset.view; });
    window.scrollTo(0, 0);
    if (b.dataset.view === "stats") loadStats();
    if (b.dataset.view === "about") loadLog();
  });

  SLIDERS.forEach(function (id) {
    var el = $(id);
    el.addEventListener("input", function () { paint(el); });
    el.addEventListener("change", function () {
      var v = parseInt(el.value, 10);
      /* These take 0 (automatic) or a value from a minimum up. */
      if (id === "charge_resume" && v < 20) v = 0;
      if (id === "temp_resume" && v < 25) v = 0;
      el.value = v;
      paint(el);
      set(id, id === "vibrator_strength" ? VIBR[v] : v);
    });
  });
  SWITCHES.forEach(function (id) {
    $(id).addEventListener("change", function () {
      set(id, id === "color_mode" ? (this.checked ? 2 : 1) : this.checked ? 1 : 0);
    });
  });
  SELECTS.forEach(function (id) {
    $(id).addEventListener("change", function () { set(id, this.value); });
  });
  Object.keys(SEGS).forEach(function (id) {
    $(id).addEventListener("click", function (e) {
      var b = e.target.closest("button");
      if (b && !b.disabled) set(SEGS[id], b.dataset.v);
    });
  });
  $("torch").addEventListener("click", function (e) {
    var b = e.target.closest("button");
    if (!b || b.disabled) return;
    exec("echo " + b.dataset.v + " > /proc/perfmgr/torch_brightness").then(function (r) {
      if (r.errno) { toast(t("fail")); return; }
      all("#torch button", function (x) { mark(x, x === b); });
      toast(t(b.dataset.v === "0" ? "torch_off" : "torch_on"));
    });
  });

  $("color_reset").addEventListener("click", function () {
    var cmd = [["red", 256], ["green", 256], ["blue", 256], ["saturation", 100], ["hue", 0]]
      .map(function (k) { return T + " set color_" + k[0] + " " + k[1]; }).join("; ");
    exec(cmd).then(function () { toast(t("color_done")); load(); });
  });
  $("mon_reset").addEventListener("click", function () {
    exec("echo 1 > /sys/kernel/battery_monitor/reset").then(function () {
      toast(t("drain_done")); loadStats();
    });
  });
  $("reset_all").addEventListener("click", function () {
    ask(t("reset_ask"), t("reset_yes"), function () {
      exec(T + " reset").then(function (r) {
        toast(t(r.stdout.indexOf("OK") === 0 ? "reset_done" : "fail")); load();
      });
    });
  });

  /* ---------- ASCII begonia of the header ---------- */
  (function () {
    var cv = $("flower"), cx = cv.getContext("2d"), RAMP = " .:-=+*#%@";
    var still = matchMedia("(prefers-reduced-motion: reduce)").matches;
    var CW = 3, CH = 4.1, w = 0, h = 0, cols = 0, rows = 0;

    function size() {
      var d = window.devicePixelRatio || 1;
      w = cv.clientWidth; h = cv.clientHeight;
      cv.width = w * d; cv.height = h * d;
      cx.setTransform(d, 0, 0, d, 0, 0);
      cx.font = "700 4.6px 'Space Mono', monospace";
      cx.textBaseline = "top";
      cols = Math.floor(w / CW); rows = Math.floor(h / CH);
    }

    /* Brightness of a five-petal layer at polar (r, a); 0 outside of it. */
    function petals(r, a, reach, light) {
      var p = Math.abs(Math.cos(2.5 * a)), edge = reach * (0.5 + 0.5 * Math.pow(p, 0.6));
      if (r > edge) return 0;
      var k = r / edge;
      return Math.max(0.12, 0.16 + 0.5 * p * k + 0.12 * Math.cos(r * 34) * k + 0.22 * light);
    }

    function draw(ms) {
      var rot = ms / 5200, R = Math.min(h * 0.62, w * 0.42), i, j;
      cx.clearRect(0, 0, w, h);
      for (j = 0; j < rows; j++) for (i = 0; i < cols; i++) {
        var x = (i + 0.5) * CW - w / 2, y = (j + 0.5) * CH - h / 2;
        /* The flower leans back and to one side. */
        var u = (x * 0.96 + y * 0.28) / R, v = (y * 0.96 - x * 0.28) / R / 0.74;
        var r = Math.hypot(u, v), a = Math.atan2(v, u);
        if (r > 1.02) continue;
        var light = Math.cos(a + 2.2), b;
        if (r < 0.13) b = 0.75 + 0.25 * Math.cos(9 * (a - rot));
        else b = petals(r, a - rot - 0.63, 0.62, light) || petals(r, a - rot, 1, light) * (r < 0.7 ? 0.7 : 1);
        if (b <= 0) continue;
        b = Math.min(1, b * 1.15);
        cx.fillStyle = "rgba(237,237,237," + (0.35 + 0.65 * b).toFixed(2) + ")";
        cx.fillText(RAMP[Math.max(1, Math.round(b * 9))], i * CW, j * CH);
      }
    }

    var last = 0;
    function tick(ms) {
      requestAnimationFrame(tick);
      if (ms - last < 90 || window.scrollY > 110 || $("ask").open) return;
      last = ms;
      draw(ms);
    }
    function start() { size(); draw(1200); }
    start();
    if (document.fonts && document.fonts.ready) document.fonts.ready.then(start);
    window.addEventListener("resize", start);
    if (!still) requestAnimationFrame(tick);
  })();

  /* ---------- start ---------- */
  setLang(savedLang() || (/^es/i.test(navigator.language) ? "es" : "en"));
  if (typeof ksu === "undefined") { $("nobridge").hidden = false; return; }
  load().then(loadStats);
  setInterval(function () {
    if (!document.hidden && !$("view-stats").hidden) loadStats();
  }, 3000);
})();
