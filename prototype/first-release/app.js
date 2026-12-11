/* Lookout for iOS: throwaway prototype board.
   Every value is read from data/*.json (the published snapshot); this file only words, formats and draws. */
(async function () {
  const j = (p) => fetch(p).then((r) => r.json());
  const [S, STATIONS, CUR, SALMON] = await Promise.all([
    j("data/dashboard.json"), j("data/stations.json"), j("data/current.json"), j("data/dashboard-salmon-run.json"),
  ]);
  await document.fonts.load('300 40px "Lexend Variable"');
  await document.fonts.load('500 16px "Lexend Variable"');
  await document.fonts.ready;

  const TZ = S.station.tz;
  const BUILT = S.built_at_ms;
  const C = S.current;
  const TC = S.temperature_context;

  /* ---------- formatting (words only, no comparisons) ---------- */
  const f = (ms, o) => new Intl.DateTimeFormat("en-US", { timeZone: TZ, ...o }).format(ms).replace(/ /g, " ");
  const clock = (ms) => f(ms, { hour: "numeric", minute: "2-digit" }).toLowerCase();
  const stamp = (ms) => f(ms, { weekday: "short", month: "short", day: "numeric" }) + ", " + clock(ms);
  const dayKey = (ms) => f(ms, { year: "numeric", month: "2-digit", day: "2-digit" });
  const hourText = (h) => (h === 0 ? "midnight" : h === 12 ? "noon" : h < 12 ? h + " am" : h - 12 + " pm");
  const deg = (v, d = 0) => v.toFixed(d).replace("-", "−") + "°";
  const signed = (v) => (v < 0 ? "−" + Math.abs(v) : "+" + v);
  const inch = (v, d = 2) => v.toFixed(d);
  const dur = (ms) => {
    const m = Math.floor(ms / 60000);
    if (m < 1) return "under 1 m";
    if (m < 60) return m + " m";
    const h = Math.floor(m / 60);
    if (h < 24) return m % 60 ? h + " h " + (m % 60) + " m" : h + " h";
    return Math.floor(h / 24) + " d " + (h % 24) + " h";
  };
  const durShort = (ms) => {
    const m = Math.floor(ms / 60000);
    if (m < 60) return m + " min";
    const h = Math.floor(m / 60);
    return h < 48 ? h + " h" : Math.floor(h / 24) + " d";
  };
  const station = (s) => s.name; /* names show as the station index spells them, as on the web */
  const NAME = station(S.station);
  const ago = (ms) => { const m = Math.floor((BUILT - ms) / 60000); return m < 180 ? (m < 60 ? m + " min" : Math.floor(m / 60) + " h " + (m % 60) + " m") : durShort(BUILT - ms); };
  /* the now rule stands off a data fill: segments between gaps, each gap [a, b] in y */
  const nowRule = (x, y0, y1, gaps) => { let g = "", cur = y0; gaps.sort((p, q) => p[0] - q[0]).forEach(([a, b]) => { if (a > cur) g += `<line class="c-nowrule" x1="${x}" x2="${x}" y1="${cur}" y2="${a}"/>`; cur = Math.max(cur, b); }); if (y1 > cur) g += `<line class="c-nowrule" x1="${x}" x2="${x}" y1="${cur}" y2="${y1}"/>`; return g; };

  /* ---------- svg helpers ---------- */
  const sc = (d0, d1, r0, r1) => (v) => r0 + ((v - d0) / (d1 - d0 || 1)) * (r1 - r0);
  const svg = (w, h, inner, cls = "") => `<svg class="${cls}" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" aria-hidden="true">${inner}</svg>`;
  const pts = (a) => a.map((p) => p[0].toFixed(1) + "," + p[1].toFixed(1)).join(" ");
  const nowDot = (x, y, r = 5.5) => `<circle class="c-nowdot" cx="${x}" cy="${y}" r="${r}"/>`;

  /* ---------- the day chart (hero, zoom, widgets): today against the usual band ---------- */
  const today = dayKey(S.observed_at_ms);
  const R = S.condition_ribbon;
  const slots = [];
  for (let i = 0; i < R.temperature_f.length; i++) {
    const ms = R.start_ms + i * R.slot_minutes * 60000;
    if (dayKey(ms) !== today) continue;
    const hh = +f(ms, { hour: "2-digit", hour12: false }) % 24;
    const mm = +f(ms, { minute: "2-digit" });
    slots.push({ x: hh + mm / 60, t: R.temperature_f[i], r: R.rain_in[i] });
  }
  const band = TC.usual_band.hours;
  function dayChart(o) {
    const W = o.w, left = o.yLabels === false ? 6 : 34, right = 10, top = o.top ?? (o.ax ? 36 : 22), ph = o.ph;
    const rainH = o.rain === false ? 0 : 16;
    const axisH = o.axis === false ? 0 : o.ax ? 34 : 20;
    const gap = rainH ? 8 : 0;
    const H = top + ph + gap + rainH + axisH + 2;
    const vals = [...band.map((b) => b.q1), ...band.map((b) => b.q3), ...slots.filter((s) => s.t !== null).map((s) => s.t)];
    const lo = Math.floor((Math.min(...vals) - 1) / 10) * 10, hi = Math.ceil((Math.max(...vals) + 1) / 10) * 10;
    const x = sc(0, 24, left, W - right), y = sc(lo, hi, top + ph, top);
    let g = "";
    for (let t = lo; t <= hi; t += 10) {
      g += `<line class="c-grid" x1="${left}" x2="${W - right}" y1="${y(t)}" y2="${y(t)}"/>`;
      if (o.yLabels !== false) g += `<text x="0" y="${y(t) + 4}">${t}°</text>`;
    }
    g += `<line class="c-base" x1="${left}" x2="${W - right}" y1="${top + ph}" y2="${top + ph}"/>`;
    const up = [[x(0), y(band[0].q3)], ...band.map((b, h) => [x(h + 0.5), y(b.q3)]), [x(24), y(band[23].q3)]];
    const dn = [[x(24), y(band[23].q1)], ...band.map((b, h) => [x(h + 0.5), y(b.q1)]).reverse(), [x(0), y(band[0].q1)]];
    g += `<polygon class="c-band" points="${pts([...up, ...dn])}"/>`;
    g += `<polyline class="c-med" points="${pts([[x(0), y(band[0].median)], ...band.map((b, h) => [x(h + 0.5), y(b.median)]), [x(24), y(band[23].median)]])}"/>`;
    const line = slots.filter((s) => s.t !== null).map((s) => [x(s.x), y(s.t)]);
    g += `<polyline class="c-today" points="${pts(line)}"/>`;
    const last = line[line.length - 1];
    g += nowDot(last[0], last[1]);
    const lbl = `now ${deg(S.current.temperature_f)}`;
    g += `<text class="lbl-now" x="${last[0] - 10}" y="${last[1] - 10}" text-anchor="end">${lbl}</text>`;
    let yy = top + ph + gap;
    if (rainH) {
      g += `<line class="c-base" x1="${left}" x2="${W - right}" y1="${yy + rainH}" y2="${yy + rainH}"/>`;
      const bw = (W - right - left) / 96;
      slots.forEach((s) => {
        if (!s.r) return;
        const h = Math.max(2, Math.min(rainH, (s.r / 0.05) * rainH));
        g += `<rect class="c-ribrain" x="${x(s.x)}" y="${yy + rainH - h}" width="${Math.max(1.5, bw - 0.6)}" height="${h}"/>`;
      });
      if (o.yLabels !== false) g += `<text x="0" y="${yy + rainH - 2}">rain</text>`;
      yy += rainH;
    }
    if (axisH) {
      (W < 200 ? [[0, "12a"], [6, "6a"], [12, "noon"], [18, "6p"]] : [[0, "12 am"], [6, "6 am"], [12, "noon"], [18, "6 pm"]]).forEach(([h, t], i) => {
        g += `<text x="${x(h)}" y="${yy + (o.ax ? 27 : 16)}" text-anchor="${i === 0 ? "start" : "middle"}">${t}</text>`;
      });
    }
    return { svg: svg(W, H, g), h: H };
  }

  /* ---------- the hero ---------- */
  const TODAYP = TC.periods[0], TENDAYS = TC.ten_days, TODAYUSUAL = TENDAYS[TENDAYS.length - 1];
  const nd = TC.usual_band.now_delta;
  const deltaWords = nd.delta_f === 0 ? "at usual" : `${signed(nd.delta_f)}° on usual`;
  const deltaLine = `${deltaWords} for ${hourText(nd.hour)}`;
  const rainTab = S.rain_tab.recent.rain_in;
  const rainToday = C.rain_today_in, rainYesterday = rainTab[rainTab.length - 2];
  const bandBasis = `usual band: middle half of ${TC.usual_band.years.join(", ")} at each hour`;

  function hero(o = {}) {
    const w = o.w ?? 329;
    const ch = dayChart({ w, ph: o.ph ?? 150, ...(o.ax ? { yLabels: false, ax: true } : {}) });
    return `<div class="tile now" style="${o.style || ""}">
      <div class="hero-top"><div><div class="display">${Math.round(C.temperature_f)}°</div></div>
        <div class="stats"><div class="stat">${deg(TODAYP.high)}<small>high today</small></div><div class="stat">${deg(TODAYP.low)}<small>low today</small></div></div></div>
      <div class="finding" style="margin-top:12px">${deltaLine}</div>
      <div class="rainline">Rain today ${inch(rainToday)} in · yesterday ${inch(rainYesterday)} in</div>
      <div style="margin-top:12px;margin-left:-0px">${ch.svg}</div>
      <div class="stand basis">${bandBasis}</div>
    </div>`;
  }

  /* ---------- the rain tile (rain leads: last rain within 3 hours) ---------- */
  const RN = S.rain_now, L3 = RN.last_3_hours;
  const ev = S.active_rain_event;
  const usualEvent = S.rain_events.all_time.median_in;
  const wyCum = S.rain_tab.water_years[S.rain_tab.water_years.length - 1].cumulative_in.filter((v) => v !== null);
  const wyTotal = wyCum[wyCum.length - 1];
  const U2D = S.rain_tab.usual_to_date;
  const wh7 = S.wet_hours.last_7_days, wh30 = S.wet_hours.last_30_days;
  function storyChart(w, ax) {
    const h = ax ? 150 : 96, left = 4, right = 10, top = ax ? 34 : 8, base = ax ? 118 : 68;
    const n = L3.rain_in.length;
    const x = sc(0, n, left, w - right);
    const maxBar = Math.max(0.02, ...L3.rain_in);
    const yb = sc(0, maxBar, base, top + 14);
    const yt = sc(0, Math.max(0.05, ...L3.total_in), base, top);
    let g = `<line class="c-grid" x1="${left}" x2="${w - right}" y1="${top + 14}" y2="${top + 14}"/><line class="c-base" x1="${left}" x2="${w - right}" y1="${base}" y2="${base}"/>`;
    L3.rain_in.forEach((v, i) => { if (v > 0) g += `<rect class="c-rain" x="${x(i)}" y="${yb(v)}" width="${(w - right - left) / n - 1}" height="${base - yb(v)}"/>`; });
    const line = L3.total_in.map((v, i) => [x(i + 0.5), yt(v)]);
    g += `<polyline class="c-rainline" points="${pts(line)}"/>` + nowDot(line[n - 1][0], line[n - 1][1]);
    const t0 = L3.start_ms;
    [[0, clock(t0)], [n / 2, clock(t0 + (n / 2) * 5 * 60000)]].forEach(([i, t], k) => (g += `<text x="${x(i)}" y="${base + (ax ? 28 : 18)}" text-anchor="${k ? "middle" : "start"}">${t}</text>`));
    g += `<text x="${w - right}" y="${base + (ax ? 28 : 18)}" text-anchor="end">now</text>`;
    g += `<text class="lbl-now" x="${line[n - 1][0] - 10}" y="${line[n - 1][1] - 9}" text-anchor="end">${inch(L3.total_in[n - 1])} in</text>`;
    return svg(w, h, g);
  }
  function rainTile(o = {}) {
    const w = o.w ?? 329;
    const since = clock(RN.event_start_ms);
    /* a stale snapshot has no honest "ago": it counts from the build, so say the time instead */
    const story = o.stale && !RN.raining
      ? `Rain stopped at ${clock(RN.last_rain_ms)} · <b style="font-weight:600">${inch(RN.event_total_in)} in</b> since ${since}`
      : RN.raining
      ? `Raining · <b style="font-weight:600">${inch(RN.event_total_in)} in</b> since ${since}`
      : `Rain stopped ${ago(RN.last_rain_ms)} ago · <b style="font-weight:600">${inch(RN.event_total_in)} in</b> since ${since}`;
    const season = `<div class="season" style="${o.wide ? "margin-top:0;padding-top:0;border:0" : ""}">
      <div class="srow">
        <div><div class="kicker">Rain since Oct 1</div><div class="fact" style="margin-top:4px">${inch(wyTotal)}<span class="u">in</span></div></div>
        <div class="sright"><div class="finding sfind">${U2D.verdict} than usual</div><div class="stand sstand">usual by now ${inch(U2D.usual_in)} in</div></div></div>
      <div class="meter"><span class="lab">Last 7 days</span><span class="track"><i style="width:${(wh7.wet_hours / wh7.countable_hours) * 100}%"></i></span><span class="v">${wh7.wet_hours} of ${wh7.countable_hours} h wet</span></div>
      <div class="meter"><span class="lab">Last 30 days</span><span class="track"><i style="width:${(wh30.wet_hours / wh30.countable_hours) * 100}%"></i></span><span class="v">${wh30.wet_hours} of ${wh30.countable_hours} h wet</span></div>
    </div>`;
    const cw = o.wide ? w : w;
    return `<div class="tile" style="${o.style || ""}">
      <div class="kicker" style="display:flex;align-items:center;gap:8px"><span class="ring ${RN.raining ? "live" : ""}"></span>${RN.raining ? "Raining" : "Rain"}</div>
      <div class="lead" style="margin-top:8px">${story}</div>
      <div style="margin-top:12px">${storyChart(cw, o.ax)}</div>
      <div style="display:flex;gap:16px;margin-top:2px"><span class="legend"><i class="bar"></i>rain each 5 min</span><span class="legend"><i class="line"></i>event total</span></div>
      ${o.noSeason ? "" : season}
    </div>`;
  }

  /* ---------- mosaic tiles ---------- */
  const MW = 142; // chart width inside a phone tile
  function tempMini(w = MW) {
    const rows = { u: 18, t: 46 }, lab = 46;
    const nums = [TODAYP.low, TODAYP.high, TODAYUSUAL.usual_low, TODAYUSUAL.usual_high, C.temperature_f];
    const x = sc(Math.min(...nums) - 2, Math.max(...nums) + 2, lab + 6, w - 6);
    let g = `<text x="0" y="${rows.u + 4}">usual</text><text x="0" y="${rows.t + 4}">today</text>`;
    g += `<rect class="c-band" x="${x(TODAYUSUAL.usual_low)}" y="${rows.u - 7}" width="${x(TODAYUSUAL.usual_high) - x(TODAYUSUAL.usual_low)}" height="14" rx="4"/>`;
    g += `<line class="c-whisk" x1="${x(TODAYP.low)}" x2="${x(TODAYP.high)}" y1="${rows.t}" y2="${rows.t}"/><circle class="c-end" cx="${x(TODAYP.low)}" cy="${rows.t}" r="2.5"/><circle class="c-end" cx="${x(TODAYP.high)}" cy="${rows.t}" r="2.5"/>`;
    g += `<rect class="c-iqr" x="${x(TODAYP.q1)}" y="${rows.t - 6}" width="${x(TODAYP.q3) - x(TODAYP.q1)}" height="12" rx="3"/>`;
    g += nowRule(x(C.temperature_f), 4, 60, [[rows.t - 10, rows.t + 10]].concat(C.temperature_f >= TODAYUSUAL.usual_low && C.temperature_f <= TODAYUSUAL.usual_high ? [[rows.u - 10, rows.u + 10]] : []));
    return svg(w, 64, g);
  }
  function tenMini(w = MW) {
    const d = TENDAYS;
    const nums = d.flatMap((r) => [r.low, r.high, r.usual_low, r.usual_high]);
    const y = sc(Math.min(...nums) - 2, Math.max(...nums) + 2, 62, 2);
    const cw = w / d.length;
    let g = "";
    d.forEach((r, i) => {
      const cx = i * cw + cw / 2;
      g += `<rect class="c-band" x="${cx - cw / 2 + 1}" y="${y(r.usual_high)}" width="${cw - 2}" height="${y(r.usual_low) - y(r.usual_high)}" rx="2"/>`;
      g += `<rect class="c-iqr" x="${cx - 2.5}" y="${y(r.high)}" width="5" height="${Math.max(2, y(r.low) - y(r.high))}" rx="2.5"/>`;
    });
    return svg(w, 64, g);
  }
  const wr = S.wind_rose.windows[0];
  function windMini(w = MW) {
    const b = wr.bins, mx = Math.max(...b.map((x) => x.average_mph));
    const bw = w / 16, y = sc(0, mx, 46, 8);
    const cur = Math.round(C.wind_dir_deg / 22.5) % 16;
    let g = `<line class="c-base" x1="0" x2="${w}" y1="47" y2="47"/>`;
    b.forEach((r, i) => (g += `<rect class="c-wind" x="${i * bw + 1}" y="${y(r.average_mph)}" width="${bw - 2}" height="${47 - y(r.average_mph)}" rx="1.5"/>`));
    g += nowDot(cur * bw + bw / 2, y(b[cur].average_mph) - 8, 4.5);
    [["N", 0], ["E", 4], ["S", 8], ["W", 12]].forEach(([t, i]) => (g += `<text x="${i * bw + bw / 2}" y="62" text-anchor="middle">${t}</text>`));
    return svg(w, 64, g);
  }
  function traceMini(vals, w = MW, cls = "c-line", labels = true) {
    const lo = Math.min(...vals), hi = Math.max(...vals);
    const x = sc(0, vals.length - 1, 4, w - 8), y = sc(lo, hi, labels ? 42 : 56, 8);
    const l = vals.map((v, i) => [x(i), y(v)]);
    let g = `<line class="c-base" x1="0" x2="${w}" y1="${labels ? 50 : 62}" y2="${labels ? 50 : 62}"/><polyline class="${cls}" points="${pts(l)}"/>${nowDot(l[l.length - 1][0], l[l.length - 1][1], 4.5)}`;
    if (labels) g += `<text x="0" y="63">24 h ago</text><text x="${w}" y="63" text-anchor="end">now</text>`;
    return svg(w, 64, g);
  }
  const sol = S.solar_tab.last_24h;
  function sunMini(w = MW) {
    const v = sol.solar_wm2, mx = Math.max(...v);
    const x = sc(0, v.length - 1, 4, w - 8), y = sc(0, mx, 46, 6);
    const l = v.map((q, i) => [x(i), y(q)]);
    let g = `<line class="c-base" x1="0" x2="${w}" y1="47" y2="47"/><polyline class="c-sun" points="${pts(l)}"/>${nowDot(l[l.length - 1][0], 46, 4.5)}`;
    g += `<text x="0" y="63">24 h ago</text><text x="${w}" y="63" text-anchor="end">now</text>`;
    return svg(w, 64, g);
  }
  const SM = S.sun_moon;
  function dayMini(w = MW) {
    const dayStart = SM.sunrise_ms - (+f(SM.sunrise_ms, { hour: "2-digit", hour12: false }) % 24) * 3600e3 - +f(SM.sunrise_ms, { minute: "2-digit" }) * 60e3;
    const x = sc(dayStart, dayStart + 24 * 3600e3, 4, w - 4);
    const nowx = x(Math.min(S.observed_at_ms, dayStart + 24 * 3600e3));
    let g = `<line class="c-base" x1="4" x2="${w - 4}" y1="30" y2="30"/>`;
    g += `<rect class="c-sunbar" x="${x(SM.sunrise_ms)}" y="22" width="${x(SM.sunset_ms) - x(SM.sunrise_ms)}" height="16" rx="3"/>`;
    g += `<line class="c-nowrule" x1="${nowx}" x2="${nowx}" y1="12" y2="48"/>`;
    g += `<text x="${x(SM.sunrise_ms)}" y="62" text-anchor="middle">${clock(SM.sunrise_ms).replace(" am", "")}</text><text x="${x(SM.sunset_ms)}" y="62" text-anchor="middle">${clock(SM.sunset_ms).replace(" pm", "")}</text>`;
    return svg(w, 64, g);
  }
  const mt = (title, value, unit, delta, mini, extra = "") => `<div class="mtile"><div class="kicker">${title}</div><div class="fact">${value}${unit ? `<span class="u">${unit}</span>` : ""}</div><div class="stand">${delta}</div><div class="mini">${mini}${extra}</div></div>`;
  const dir16 = wr.bins[Math.round(C.wind_dir_deg / 22.5) % 16].direction;
  const pTrace = S.outdoor_trace.pressure_inhg, hTrace = S.outdoor_trace.humidity_pct;
  const dlm = Math.floor(SM.daylight_minutes);
  const dchg = SM.daylight_change_minutes;
  const T10 = TC.ten_day_highs;
  const solToday = sol.energy_kwh_m2, solPrev = sol.previous_kwh_m2;
  function insideTile() {
    const rows = S.indoor.map((r) => {
      const v = r.trace.temperature_f, lo = Math.min(...v), hi = Math.max(...v), x = sc(0, v.length - 1, 2, 54), y = sc(lo, hi, 22, 4);
      const l = v.map((q, i) => [x(i), y(q)]);
      return `<div style="display:flex;align-items:center;justify-content:space-between;gap:6px;margin-top:8px"><div><div class="kicker" style="font-size:12px">${r.name}</div><div style="font-size:22px;line-height:1.15;font-weight:300">${deg(r.temperature_f, 1)} <span style="font-size:13px;color:var(--ink-2);font-weight:400">${Math.round(r.humidity_pct)}%</span></div></div>${svg(58, 26, `<polyline class="c-line" points="${pts(l)}"/>${nowDot(l[l.length - 1][0], l[l.length - 1][1], 3.5)}`)}</div>`;
    }).join("");
    return `<div class="mtile"><div class="kicker">Inside</div>${rows}</div>`;
  }
  function mosaic() {
    return `<div class="mosaic">
      ${mt("Temperature", deg(C.temperature_f), "", `high ${deg(TODAYP.high)}, ${deltaWords}`, tempMini())}
      ${mt(S.tile_titles.ten_days, `${signed(T10.delta_f)}°`, "", "last 10 days", tenMini(), `<div class="legend"><i></i>usual range</div>`)}
      ${mt("Wind", Math.round(C.wind_speed_mph), "mph", `from ${dir16}, gust ${Math.round(C.wind_gust_mph)} mph`, windMini())}
      ${mt("Pressure", inch(C.barometer_inhg), "inHg", `${C.barometer_trend} over 3 hours`, traceMini(pTrace))}
      ${mt("Humidity", `${Math.round(C.humidity_pct)}%`, "", `dew point ${deg(C.dew_point_f)}`, traceMini(hTrace))}
      ${mt("Sun today", inch(solToday), "kWh/m²", `all of yesterday ${inch(solPrev)} kWh/m²`, sunMini())}
      ${mt("Daylight", `${Math.floor(dlm / 60)} h ${dlm % 60} m`, "", `${Math.abs(dchg)} min ${dchg < 0 ? "shorter" : "longer"} than yesterday`, dayMini())}
      ${insideTile()}
    </div>`;
  }

  /* ---------- sources footer ---------- */
  function sources() {
    const rows = [
      ["Temperature", `outdoor sensor, against ±7 days around this date in earlier years (${TC.usual_band.years.join(", ")}).`],
      ["Highs over usual", `outdoor sensor, the last ten days' highs against their usual highs.`],
      ["Rain", `${S.rain_events.counts.events} rain events this water year, ${S.rain_events.all_time.count} since ${f(Date.parse(S.record_depth.first_day), { month: "short", day: "numeric", year: "numeric", timeZone: "UTC" })}. Last rain ${clock(RN.last_rain_ms)}.`],
      ["Wind", `outdoor sensor, ${wr.readings} readings in the last 24 hours.`],
      ["Pressure and humidity", `outdoor sensor, hourly over the last 24 hours.`],
      ["Sun today", `solar sensor, kWh/m² for the day so far.`],
      ["Daylight", `sunrise and sunset for the station's location.`],
      ["Inside", `${S.indoor.map((r) => r.name).join(" and ")}, hourly over the last 24 hours.`],
    ];
    return `<div class="sources"><h2>Sources</h2><dl>${rows.map(([n, t]) => `<div><dt>${n}</dt><dd>${t}</dd></div>`).join("")}</dl>
      <div class="fold"><span>How these are worked out</span><i></i></div>
      <div class="ver">Lookout · ${NAME} · snapshot ${S.schema_version}, built ${clock(BUILT)}</div></div>`;
  }

  /* ---------- system glyphs ---------- */
  const G = {
    updown: `<svg width="14" height="22" viewBox="0 0 14 22" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M2.5 8.5 7 4l4.5 4.5M2.5 13.5 7 18l4.5-4.5"/></svg>`,
    back: `<svg width="12" height="20" viewBox="0 0 12 20" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="M10 2 2.5 10 10 18"/></svg>`,
    check: `<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="m2.5 9.5 4.2 4.2L15.5 4.5"/></svg>`,
    chevdown: `<svg width="14" height="9" viewBox="0 0 14 9" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="m1.5 1.5 5.5 5.5 5.5-5.5"/></svg>`,
    drop: `<svg width="13" height="16" viewBox="0 0 13 16" fill="currentColor"><path d="M6.5 0c.3.3 6 6.2 6 9.7a6 6 0 0 1-12 0C.5 6.2 6.2.3 6.5 0Z"/></svg>`,
  };
  const status = (time, off) => `<div class="statusbar"><span>${time}</span><span class="r">
    ${off ? `<span style="font-size:13px;font-weight:600">No Service</span>` : `<svg width="18" height="12" viewBox="0 0 18 12" fill="currentColor"><rect x="0" y="8" width="3" height="4" rx="1"/><rect x="5" y="5.5" width="3" height="6.5" rx="1"/><rect x="10" y="3" width="3" height="9" rx="1"/><rect x="15" y="0" width="3" height="12" rx="1"/></svg>
    <svg width="17" height="12" viewBox="0 0 17 12" fill="currentColor"><path d="M8.5 2.3c2.4 0 4.6.9 6.3 2.5l1-1.1A10.4 10.4 0 0 0 8.5.8 10.400 10.400 0 0 0 1.200 3.700l1 1.100a8.900 8.900 0 0 1 6.300-2.500Zm0 3.500c1.400 0 2.700.5 3.700 1.400l1-1.100a7.300 7.300 0 0 0-9.500 0l1 1.100c1-.9 2.300-1.400 3.800-1.400Zm0 3.300c.7 0 1.300.3 1.800.7L8.500 11.700 6.700 9.800c.5-.4 1.100-.7 1.800-.7Z"/></svg>`}
    <svg width="27" height="13" viewBox="0 0 27 13" fill="none"><rect x=".5" y=".5" width="22" height="12" rx="3.800" stroke="currentColor" opacity=".4"/><rect x="2" y="2" width="19" height="9" rx="2.500" fill="currentColor"/><path d="M24 4.500v4c.8-.3 1.500-1.100 1.500-2s-.7-1.700-1.500-2Z" fill="currentColor" opacity=".5"/></svg></span></div>`;
  const ipadStatus = (time) => `<div class="statusbar"><span class="l"><span>${time}</span><span>${f(BUILT, { weekday: "short", month: "short", day: "numeric" })}</span></span><span class="r">
    <svg width="17" height="12" viewBox="0 0 17 12" fill="currentColor"><path d="M8.5 2.3c2.4 0 4.6.9 6.3 2.5l1-1.1A10.4 10.4 0 0 0 8.5.8 10.400 10.400 0 0 0 1.200 3.700l1 1.100a8.900 8.900 0 0 1 6.300-2.500Zm0 3.500c1.400 0 2.700.5 3.700 1.400l1-1.100a7.300 7.300 0 0 0-9.500 0l1 1.100c1-.9 2.300-1.400 3.800-1.400Zm0 3.300c.7 0 1.300.3 1.800.7L8.500 11.700 6.700 9.800c.5-.4 1.100-.7 1.800-.7Z"/></svg><span>100%</span>
    <svg width="27" height="13" viewBox="0 0 27 13" fill="none"><rect x=".5" y=".5" width="22" height="12" rx="3.800" stroke="currentColor" opacity=".4"/><rect x="2" y="2" width="19" height="9" rx="2.500" fill="currentColor"/><path d="M24 4.500v4c.8-.3 1.500-1.100 1.500-2s-.7-1.700-1.500-2Z" fill="currentColor" opacity=".5"/></svg></span></div>`;
  const devClock = clock(BUILT).replace(" pm", "").replace(" am", "");

  /* ---------- live line ---------- */
  /* The stale rule is the web's, not the snapshot's: web/src/format.ts STALE_AFTER_MS = 15 min, words from dataAge().
     Nothing in the snapshot carries it, so this prototype copies it and flags it as an open question. */
  const STALE_AFTER_MS = 15 * 60000;
  const age = Math.round((BUILT - S.observed_at_ms) / 60000);
  function liveLine(st) {
    if (!st) return `<div class="live"><span class="dot"></span><span><b>${stamp(S.observed_at_ms)}</b> · ${age} min ago</span></div>`;
    const ageMs = Math.max(0, st.nowMs - S.observed_at_ms);
    const stale = ageMs > STALE_AFTER_MS;
    const line = stale
      ? `<span><b>${stamp(S.observed_at_ms)}</b></span><span class="chip">Stale: ${dur(ageMs)} old</span>`
      : `<span><b>${stamp(S.observed_at_ms)}</b> · ${dur(ageMs)} ago</span>`;
    return `<div class="live${stale ? " stale" : ""}"><span class="dot"></span>${line}</div>${st.offline ? `<div class="offnote">Offline. Showing the last saved snapshot.</div>` : ""}`;
  }
  const gearPts = Array.from({ length: 16 }, (_, i) => { const r = i % 2 ? 7.6 : 10.2, a = (i / 16) * 2 * Math.PI - Math.PI / 16; return (11 + r * Math.cos(a)).toFixed(2) + "," + (11 + r * Math.sin(a)).toFixed(2); }).join(" ");
  G.gear = `<svg width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round"><polygon points="${gearPts}"/><circle cx="11" cy="11" r="3"/></svg>`;

  /* ---------- servers (visited list; the second is a labelled sample) ---------- */
  const DEFAULT_SERVER = "https://lookout.stonecover.com";
  const SAMPLE_SERVER = "https://lookout.example.org";
  const host = (u) => u.replace(/^https:\/\//, "");
  const SERVERS = [
    { url: DEFAULT_SERVER, count: STATIONS.stations.length },
    { url: SAMPLE_SERVER, count: 3, sample: true },
  ];
  const nStations = (n) => `${n} station${n === 1 ? "" : "s"}`;

  /* ---------- station menu: stations, then a nested Server submenu ---------- */
  const chevR = `<svg width="9" height="14" viewBox="0 0 9 14" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="m1.5 1.5 5.5 5.5-5.5 5.5"/></svg>`;
  function menu(top, right, sub) {
    let inner;
    if (sub) {
      inner = `<div class="mi mback" style="border-top:0">${G.back.replace('width="12" height="20"', 'width="9" height="15"')}<div class="n" style="margin-left:10px;font-weight:600">Server</div><span></span></div>` +
        SERVERS.map((v) => `<div class="mi"><div><div class="n">${host(v.url)}</div><div class="s">${nStations(v.count)}${v.sample ? " \u00b7 sample" : ""}</div></div>${v.url === DEFAULT_SERVER ? G.check : ""}</div>`).join("");
    } else {
      inner = `<div class="mh">Stations</div>` + STATIONS.stations
        .map((s) => `<div class="mi"><div><div class="n">${station(s)}</div></div>${s.mac === S.station.mac ? G.check : ""}</div>`).join("") +
        `<div class="msec"></div><div class="mi" style="border-top:0"><div><div class="n">Server</div><div class="s">${host(DEFAULT_SERVER)}</div></div>${chevR}</div>`;
    }
    return `<div class="scrim"></div><div class="menu" style="top:${top}px;right:${right}px">${inner}</div>`;
  }

  /* ---------- phone frames ---------- */
  const navBtns = `<div class="navbtns"><button class="sysbtn" aria-label="Settings">${G.gear}</button><button class="sysbtn" aria-label="Stations">${G.updown}</button></div>`;
  function phoneOverview(o) {
    const theme = o.theme || "dark";
    const inline = !!o.scroll;
    const st = o.stale;
    const ax = !!o.ax;
    const body = `<div class="scroll" id="${o.id}">
      <div style="height:${ax ? 188 : 152}px"></div>
      <div class="pad">${liveLine(st)}</div>
      <div class="pad" style="margin-top:12px">${hero({ ax })}</div>
      <div class="pad" style="margin-top:12px">${rainTile({ ax, stale: !!st })}</div>
      ${sources()}
      <div style="height:${34 + 40}px"></div></div>`;
    const nav = inline
      ? `<div class="nav inline sys"><div class="t-inline">${NAME}</div><div class="row1"><span></span>${navBtns}</div></div>`
      : `<div class="nav sys"><div class="row1"><span></span>${navBtns}</div><div class="large">${NAME}</div></div>`;
    const time = st ? clock(st.nowMs).replace(" pm", "").replace(" am", "") : devClock;
    return `<div class="device phone"><div class="screen theme-${theme}${ax ? " ax" : ""}" data-scroll="${o.scroll || ""}" data-id="${o.id}">${body}${nav}${status(time, st && st.offline)}<div class="island"></div>${o.menu ? menu(111, 16, o.menu === "server") : ""}<div class="homebar"></div></div></div>`;
  }

  /* ---------- Settings (a sheet from the gear in the nav bar) ---------- */
  function phoneSettings(o) {
    const chk = `<span style="display:flex">${G.check}</span>`;
    const rows = SERVERS.map((v) => {
      const cell = `<div class="cell"><div><div>${host(v.url)}</div><div class="s">${nStations(v.count)}${v.sample ? ' <span class="sample">sample</span>' : ""}</div></div>${v.url === DEFAULT_SERVER ? chk : ""}</div>`;
      return o.swipe === v.url
        ? `<div class="swrow"><div class="swin">${cell}</div><div class="swdel">Delete</div></div>`
        : cell;
    }).join("");
    const err = o.state === "err";
    const field = err
      ? `<span class="field">https://lookout.exmple.org</span><span style="color:#ff453a;display:flex"><svg width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="11" cy="11" r="9"/><path d="M11 6v6M11 15.5v.1"/></svg></span>`
      : `<span class="field ph">https://</span>`;
    const foot = err
      ? `<div class="gf"><b>Could not read a station index from this address.</b> Check the spelling and that it starts with https://. Your list is unchanged.</div>`
      : `${o.added ? `<div class="gf"><b>Added ${host(SAMPLE_SERVER)}</b> (${nStations(3)}).</div>` : ""}<div class="gf" style="padding-top:${o.added ? 12 : 7}px">The address of a Lookout deployment. It is added once the app can read its stations.</div>`;
    return `<div class="device phone"><div class="screen theme-dark" data-id="${o.id}">
      <div style="position:absolute;inset:0;background:#000"></div>
      <div class="setsheet sys"><div class="sbar">Settings<span class="donebtn">Done</span></div>
        <div class="gh" style="margin-top:12px">Lookout servers</div>
        <div class="grp"><div class="cells">${rows}</div></div>
        <div class="gf" style="margin:0 16px">The app keeps each server's last station and saved snapshot. Tap a server to switch. Swipe a row to remove it.</div>
        <div class="gh">Add server</div>
        <div class="grp"><div class="cells"><div class="cell">${field}</div></div>${foot}</div>
      </div>
      ${status(devClock)}<div class="island"></div><div class="homebar"></div></div></div>`;
  }

  /* ---------- zoom content (Temperature) ---------- */
  function windowChart(w) {
    const rows = [["usual", null]].concat(TC.periods.map((p) => [{ today: "Today", yesterday: "Yesterday", "7d": "7 days", "30d": "30 days", "90d": "90 days", "365d": "365 days" }[p.status.key], p]));
    rows.push(["Full history", TC.full_history]);
    const left = 84, right = 10, rh = 34, top = 28;
    const all = [TC.full_history.low, TC.full_history.high, C.temperature_f];
    const x = sc(Math.floor(Math.min(...all) / 10) * 10, Math.ceil(Math.max(...all) / 10) * 10, left, w - right);
    const lo = Math.floor(Math.min(...all) / 10) * 10, hi = Math.ceil(Math.max(...all) / 10) * 10;
    const H = top + rows.length * rh + 26;
    let g = "";
    for (let t = lo; t <= hi; t += 20) { g += `<line class="c-grid" x1="${x(t)}" x2="${x(t)}" y1="${top - 6}" y2="${top + rows.length * rh}"/><text x="${x(t)}" y="${H - 6}" text-anchor="middle">${t}°</text>`; }
    rows.forEach(([name, p], i) => {
      const y = top + i * rh + rh / 2;
      g += `<text x="0" y="${y + 4}">${name}</text>`;
      if (p === null) {
        g += `<rect class="c-band" x="${x(TODAYUSUAL.usual_low)}" y="${y - 8}" width="${x(TODAYUSUAL.usual_high) - x(TODAYUSUAL.usual_low)}" height="16" rx="4"/>`;
      } else {
        g += `<line class="c-whisk" x1="${x(p.low)}" x2="${x(p.high)}" y1="${y}" y2="${y}"/><circle class="c-end" cx="${x(p.low)}" cy="${y}" r="3"/><circle class="c-end" cx="${x(p.high)}" cy="${y}" r="3"/><rect class="c-iqr" x="${x(p.q1)}" y="${y - 6}" width="${Math.max(2, x(p.q3) - x(p.q1))}" height="12" rx="3"/>`;
      }
    });
    g += nowRule(x(C.temperature_f), top - 6, top + rows.length * rh, rows.map(([n, p], i) => [top + i * rh + rh / 2 - 11, top + i * rh + rh / 2 + 11, p ? [p.low, p.high] : [TODAYUSUAL.usual_low, TODAYUSUAL.usual_high]]).filter((r) => C.temperature_f >= r[2][0] - 1 && C.temperature_f <= r[2][1] + 1).map((r) => [r[0], r[1]])) + `<text class="lbl-now" x="${x(C.temperature_f) + 6}" y="${top - 10}">now ${deg(C.temperature_f)}</text>`;
    return svg(w, H, g);
  }
  function tenChart(w) {
    const d = TENDAYS, left = 34, h = 150, top = 8;
    const nums = d.flatMap((r) => [r.low, r.high, r.usual_low, r.usual_high]);
    const lo = Math.floor(Math.min(...nums) / 10) * 10, hi = Math.ceil(Math.max(...nums) / 10) * 10;
    const y = sc(lo, hi, top + h, top), cw = (w - left - 6) / d.length;
    let g = "";
    for (let t = lo; t <= hi; t += 10) g += `<line class="c-grid" x1="${left}" x2="${w - 6}" y1="${y(t)}" y2="${y(t)}"/><text x="0" y="${y(t) + 4}">${t}°</text>`;
    d.forEach((r, i) => {
      const cx = left + i * cw + cw / 2;
      g += `<rect class="c-band" x="${cx - cw / 2 + 2}" y="${y(r.usual_high)}" width="${cw - 4}" height="${y(r.usual_low) - y(r.usual_high)}" rx="3"/>`;
      g += `<rect class="c-iqr" x="${cx - 4}" y="${y(r.high)}" width="8" height="${Math.max(3, y(r.low) - y(r.high))}" rx="4"/>`;
      if (i % 3 === 0 || i === d.length - 1) g += `<text x="${cx}" y="${top + h + 18}" text-anchor="middle">${f(Date.parse(r.day + "T12:00:00Z"), { month: "short", day: "numeric", timeZone: "UTC" })}</text>`;
    });
    g += `<line class="c-base" x1="${left}" x2="${w - 6}" y1="${top + h}" y2="${top + h}"/>`;
    return svg(w, top + h + 26, g);
  }
  function zoomBody(w) {
    const ch = dayChart({ w, ph: 170 });
    return `<div class="head">
      <div class="display">${Math.round(C.temperature_f)}°</div>
      <div class="finding" style="margin-top:12px;font-size:17px">${deltaLine}</div></div>
      <div class="panel" style="margin-top:20px"><h3>Today against the usual band</h3>${ch.svg}<div class="legend" style="margin-top:6px"><i></i>usual: middle half of ${TC.usual_band.years.join(", ")}</div></div>
      <div class="panel"><h3>The windows, and the whole record</h3><h4>${deg(C.temperature_f)} now sits ${TC.full_history.position} the record's middle half.</h4>${windowChart(w)}<div class="legend" style="margin-top:6px"><i style="background:var(--temp-iqr);border:0"></i>middle half &nbsp;·&nbsp; line: low to high</div></div>
      <div class="panel"><h3>Last 10 days against usual</h3>${tenChart(w)}<div class="legend" style="margin-top:6px"><i></i>usual range</div></div>`;
  }
  function phoneZoom() {
    return `<div class="device phone"><div class="screen theme-dark zoom" data-id="zoom"><div class="scroll" id="zoom"><div style="height:119px"></div>${zoomBody(361)}<div style="height:60px"></div></div>
      <div class="nav inline sys"><div class="row1"><span class="backbtn">${G.back}<span style="margin-left:4px">${NAME}</span></span><span class="sysbtn" style="visibility:hidden"></span></div><div class="t-inline">Temperature</div></div>
      ${status(devClock)}<div class="island"></div><div class="homebar"></div></div></div>`;
  }

  /* ---------- iPad ---------- */
  function ipadHero() {
    const ch = dayChart({ w: 290, ph: 130 });
    return `<div class="tile now" style="border-radius:22px;padding:22px;height:280px;display:flex;gap:24px">
      <div style="width:190px;flex:none"><div style="display:flex;justify-content:space-between;align-items:flex-start"><div class="display" style="font-size:104px">${Math.round(C.temperature_f)}\u00b0</div><div style="display:flex;flex-direction:column;gap:8px;text-align:right;padding-top:6px"><div class="stat" style="font-size:18px">${deg(TODAYP.high)}<small>high</small></div><div class="stat" style="font-size:18px">${deg(TODAYP.low)}<small>low</small></div></div></div>
        <div class="finding" style="margin-top:16px;font-size:15px;line-height:1.35">${deltaLine}</div>
        <div class="rainline" style="margin-top:6px;line-height:1.4">Rain today ${inch(rainToday)} in<br>yesterday ${inch(rainYesterday)} in</div></div>
      <div style="flex:1;min-width:0">${ch.svg}<div class="stand" style="font-size:12px;margin-top:4px;color:var(--ink-on-now)">${bandBasis}</div></div></div>`;
  }
  function ipadRain() {
    const since = clock(RN.event_start_ms);
    return `<div class="tile" style="border-radius:22px;padding:22px;height:280px;display:flex;gap:26px">
      <div style="flex:1;min-width:0"><div class="kicker" style="display:flex;align-items:center;gap:8px"><span class="ring"></span>Rain</div>
        <div class="lead" style="margin-top:8px;font-size:22px">Rain stopped ${ago(RN.last_rain_ms)} ago · <b style="font-weight:600">${inch(RN.event_total_in)} in</b> since ${since}</div>
        <div style="margin-top:16px">${storyChart(270)}</div>
        <div style="display:flex;gap:16px"><span class="legend"><i class="bar"></i>rain each 5 min</span><span class="legend"><i class="line"></i>event total</span></div></div>
      <div style="width:190px;flex:none;display:flex;flex-direction:column;justify-content:flex-end;gap:2px">
        <div class="kicker">Rain since Oct 1</div><div class="fact" style="font-size:40px;margin-top:4px">${inch(wyTotal)}<span class="u">in</span></div>
        <div class="finding" style="font-size:16px;margin-top:6px">${U2D.verdict} than usual</div><div class="stand" style="font-size:13px">usual by now ${inch(U2D.usual_in)} in</div>
        <div class="meter" style="flex-wrap:wrap;gap:4px 8px"><span class="lab" style="width:auto">Last 7 days</span><span class="v" style="width:auto;margin-left:auto">${wh7.wet_hours} of ${wh7.countable_hours} h wet</span><span class="track" style="flex:0 0 100%"><i style="width:${(wh7.wet_hours / wh7.countable_hours) * 100}%"></i></span></div>
        <div class="meter" style="flex-wrap:wrap;gap:4px 8px"><span class="lab" style="width:auto">Last 30 days</span><span class="v" style="width:auto;margin-left:auto">${wh30.wet_hours} of ${wh30.countable_hours} h wet</span><span class="track" style="flex:0 0 100%"><i style="width:${(wh30.wet_hours / wh30.countable_hours) * 100}%"></i></span></div></div></div>`;
  }
  function ipadOverview(withSheet) {
    const mw = 274;
    const tiles = mosaic().replace('class="mosaic"', 'class="mosaic" style="grid-template-columns:repeat(4,1fr);gap:16px"');
    const topbar = `<div class="nav sys" style="height:98px;background:transparent"><div style="position:absolute;left:0;right:0;top:24px;height:50px;display:flex;align-items:center;justify-content:center"><div class="titlemenu">${NAME}${G.chevdown}</div></div></div>`;
    const sheet = withSheet
      ? `<div class="scrim" style="z-index:70"></div><div class="sheet"><div class="sbar"><span style="width:80px"></span><span>Temperature</span><span class="donebtn" style="width:80px;justify-content:center">Done</span></div>
         <div class="zoom" style="padding-top:16px;height:678px;overflow:hidden">${zoomBody(608).replace('class="head"', 'class="head" style="padding:0 16px"')}</div></div>`
      : "";
    return `<div class="device ipad"><div class="screen theme-dark" data-id="ipad${withSheet ? "z" : ""}">
      <div style="position:absolute;left:24px;right:24px;top:74px">${liveLine()}
        <div style="display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:16px;margin-top:14px"><div>${ipadHero()}</div><div>${ipadRain()}</div></div>
        <div style="margin-top:16px">${tiles}</div></div>
      ${topbar}${ipadStatus(devClock)}${sheet}<div class="homebar"></div></div></div>`;
  }

  /* ---------- widgets ---------- */
  const OC = S.rain_events.open_curve;
  function evCurve(w, h, o = {}) {
    const x = sc(OC.t_ms[0], OC.t_ms[OC.t_ms.length - 1], 3, w - 8), mx = Math.max(...OC.event_in), y = sc(0, mx, h - (o.axis ? 18 : 6), o.axis ? 18 : 8);
    const l = OC.t_ms.map((t, i) => [x(t), y(OC.event_in[i])]);
    let g = `<line class="c-base" x1="0" x2="${w}" y1="${h - (o.axis ? 18 : 6)}" y2="${h - (o.axis ? 18 : 6)}"/><polyline class="c-rainline" points="${pts(l)}"/>${nowDot(l[l.length - 1][0], l[l.length - 1][1], o.r ?? 4.5)}`;
    if (o.axis) g += `<text x="0" y="${h - 3}">${clock(OC.t_ms[0])}</text><text x="${w}" y="${h - 3}" text-anchor="end">now</text>`;
    return svg(w, h, g);
  }
  const evRows = S.rain_events.events.slice(0, 4).map((e) => ({ when: f(e.start_ms, { weekday: "short" }) + " " + clock(e.start_ms), tot: inch(e.total_in), d: dur(e.duration_minutes * 60000) }));
  const rainWidget = {
    s: `<div class="kicker"><span class="ring"></span>Rain</div><div class="fact" style="margin-top:6px">${inch(RN.event_total_in)}<span class="u">in</span></div><div class="stand">stopped ${ago(RN.last_rain_ms)} ago</div><div class="mini" style="position:absolute;left:16px;right:16px;bottom:12px">${evCurve(126, 40)}</div>`,
    m: `<div class="cols"><div style="width:130px;flex:none"><div class="kicker"><span class="ring"></span>Rain</div><div class="fact" style="margin-top:6px">${inch(RN.event_total_in)}<span class="u">in</span></div><div class="stand">stopped ${ago(RN.last_rain_ms)} ago</div><div class="stand" style="margin-top:auto;font-size:12px;color:var(--ink-3)">usual event ${inch(usualEvent)} in</div></div><div style="flex:1;padding-top:2px"><div class="kicker" style="font-size:12px">since ${clock(RN.event_start_ms)}</div>${evCurve(166, 112, { axis: true })}</div></div>`,
    l: `<div class="kicker"><span class="ring"></span>Rain</div><div class="lead" style="font-size:17px;margin-top:6px">Rain stopped ${ago(RN.last_rain_ms)} ago · <b style="font-weight:600">${inch(RN.event_total_in)} in</b> since ${clock(RN.event_start_ms)}</div><div style="margin-top:8px">${evCurve(306, 92, { axis: true })}</div><div class="wlist">${evRows.slice(1, 4).map((r) => `<div><span>${r.when}</span><span><b>${r.tot} in</b> · ${r.d}</span></div>`).join("")}</div><div class="stand" style="font-size:12px;color:var(--ink-3);margin-top:6px">${inch(wyTotal)} in since Oct 1 · ${U2D.verdict} than usual</div>`,
  };
  const DS = S.dry_spell, longest = S.rain_tab.dry_spells.longest;
  function dots(n, cols, size = 10, gap = 3) {
    const vals = rainTab.slice(-n), rows = Math.ceil(n / cols);
    let g = "";
    vals.forEach((v, i) => {
      const cx = (i % cols) * (size + gap), cy = Math.floor(i / cols) * (size + gap);
      g += v >= 0.01 ? `<rect class="c-wet" x="${cx}" y="${cy}" width="${size}" height="${size}" rx="2.5"/>` : `<rect class="c-dry" x="${cx + .5}" y="${cy + .5}" width="${size - 1}" height="${size - 1}" rx="2.5"/>`;
    });
    const w = cols * (size + gap) - gap, h = rows * (size + gap) - gap;
    return { w, h, svg: svg(w, h, g) };
  }
  const dryHead = DS.days_since_rain === 0 ? "No dry spell yet" : `${DS.days_since_rain} d`;
  const dryWords = `last rain ${ago(RN.last_rain_ms)} ago`;
  const d30s = dots(30, 10, 10, 3), d30 = dots(30, 10, 11, 3), d90 = dots(90, 18, 15, 3);
  const dryWidget = {
    s: `<div class="kicker">Dry spell</div><div class="finding" style="font-size:17px;line-height:1.25;margin-top:6px">${dryHead}</div><div class="stand">rain ${ago(RN.last_rain_ms)} ago</div><div class="mini" style="position:absolute;left:16px;bottom:14px">${d30s.svg}</div><div class="stand" style="position:absolute;left:16px;bottom:14px;display:none"></div>`,
    m: `<div class="cols"><div style="width:130px;flex:none"><div class="kicker">Dry spell</div><div class="finding" style="font-size:19px;line-height:1.25;margin-top:6px">${dryHead}</div><div class="stand">${dryWords}</div><div class="stand" style="margin-top:auto;font-size:12px;color:var(--ink-3)">usual is ${DS.usual_days} days</div></div><div style="flex:1;padding-top:4px"><div class="kicker" style="font-size:12px;margin-bottom:8px">last 30 days, a day to a square</div>${d30.svg}</div></div>`,
    l: `<div class="kicker">Dry spell</div><div class="lead" style="font-size:19px;margin-top:6px">${dryHead}, ${dryWords}</div><div class="stand" style="margin-top:2px">against a usual dry spell of ${DS.usual_days} days</div><div class="kicker" style="font-size:12px;margin:14px 0 8px">last 90 days, a day to a square</div>${d90.svg}<div class="legend" style="gap:14px;margin-top:10px"><span style="display:flex;align-items:center;gap:6px"><svg width="11" height="11"><rect class="c-wet" width="11" height="11" rx="2.5"/></svg>rain</span><span style="display:flex;align-items:center;gap:6px"><svg width="11" height="11"><rect class="c-dry" x=".5" y=".5" width="10" height="10" rx="2.5"/></svg>dry</span></div><div class="stand" style="font-size:12px;color:var(--ink-3);margin-top:8px">longest dry spell on record: ${longest.days} days, ${f(Date.parse(longest.first_day + "T12:00:00Z"), { month: "short", day: "numeric", year: "numeric", timeZone: "UTC" })}</div>`,
  };
  function rangeMini(w, h = 44) {
    const nums = [TODAYP.low, TODAYP.high, TODAYUSUAL.usual_low, TODAYUSUAL.usual_high, C.temperature_f];
    const x = sc(Math.min(...nums) - 2, Math.max(...nums) + 2, 46, w - 6);
    const rows = [["usual", 10], ["today", 32]];
    let g = rows.map(([t, y]) => `<text x="0" y="${y + 4}">${t}</text>`).join("");
    g += `<rect class="c-band" x="${x(TODAYUSUAL.usual_low)}" y="3" width="${x(TODAYUSUAL.usual_high) - x(TODAYUSUAL.usual_low)}" height="14" rx="4"/>`;
    g += `<line class="c-whisk" x1="${x(TODAYP.low)}" x2="${x(TODAYP.high)}" y1="32" y2="32"/><circle class="c-end" cx="${x(TODAYP.low)}" cy="32" r="2.5"/><circle class="c-end" cx="${x(TODAYP.high)}" cy="32" r="2.5"/><rect class="c-iqr" x="${x(TODAYP.q1)}" y="26" width="${x(TODAYP.q3) - x(TODAYP.q1)}" height="12" rx="3"/>`;
    g += nowRule(x(C.temperature_f), 0, h, [[24, 40]].concat(C.temperature_f >= TODAYUSUAL.usual_low && C.temperature_f <= TODAYUSUAL.usual_high ? [[0, 20]] : []));
    return svg(w, h, g);
  }
  const tempWidget = {
    s: `<div class="kicker">Temperature</div><div class="fact" style="margin-top:6px">${deg(C.temperature_f)}</div><div class="stand">${deltaWords}</div><div class="mini" style="position:absolute;left:16px;right:16px;bottom:12px">${rangeMini(126)}</div>`,
    m: `<div class="cols"><div style="width:130px;flex:none"><div class="kicker">Temperature</div><div class="fact" style="margin-top:6px">${deg(C.temperature_f)}</div><div class="stand">${deltaWords}</div><div class="stand" style="margin-top:auto;font-size:12px;color:var(--ink-3)">for ${hourText(nd.hour)}</div></div><div style="flex:1;padding-top:2px">${dayChart({ w: 166, ph: 82, top: 18, rain: false, axis: true, yLabels: false }).svg}</div></div>`,
    l: `<div class="kicker">Temperature</div><div class="lead" style="font-size:17px;margin-top:6px"><b style="font-weight:600">${deg(C.temperature_f)}</b>, ${deltaLine}</div><div style="margin-top:6px">${dayChart({ w: 306, ph: 100, top: 20, rain: false, yLabels: true }).svg}</div><div class="wlist">${TC.periods.slice(0, 1).concat(TC.periods.slice(2, 5)).map((p) => `<div><span>${{ today: "Today", "7d": "7 days", "30d": "30 days", "90d": "90 days" }[p.status.key]}</span><span><b>${deg(p.low)} to ${deg(p.high)}</b></span></div>`).join("")}</div>`,
  };
  const wbox = (size, html) => `<div class="widget w-${size} theme-dark">${html}</div>`;
  function wallpanel(title, wd) {
    return `<figure class="fig" style="--cw:880px"><div class="wall theme-dark"><div class="wcap">${title}</div>
      <div class="wrow"><div style="display:flex;flex-direction:column;gap:22px"><div style="display:flex;gap:22px">${wbox("s", wd.s)}<div class="icons"><i></i><i></i><i></i><i></i></div></div>${wbox("m", wd.m)}</div>${wbox("l", wd.l)}</div>
      <div class="dock"><i></i><i></i><i></i><i></i></div></div>`;
  }

  /* ---------- Lock Screen ---------- */
  function lockScreen() {
    const curve = (() => {
      const w = 134, h = 22, x = sc(OC.t_ms[0], OC.t_ms[OC.t_ms.length - 1], 2, w - 6), y = sc(0, Math.max(...OC.event_in), h - 3, 3);
      const l = OC.t_ms.map((t, i) => [x(t), y(OC.event_in[i])]);
      return svg(w, h, `<polyline fill="none" stroke="rgba(255,255,255,.9)" stroke-width="2" stroke-linejoin="round" points="${pts(l)}"/><circle cx="${l[l.length - 1][0]}" cy="${l[l.length - 1][1]}" r="3.5" fill="#fff"/>`);
    })();
    const ring = (() => {
      const frac = Math.min(1, RN.event_total_in / usualEvent);
      const r = 33, cc = 2 * Math.PI * r;
      return `<svg width="76" height="76" viewBox="0 0 76 76" style="position:absolute;inset:0"><circle cx="38" cy="38" r="${r}" fill="none" stroke="rgba(255,255,255,.22)" stroke-width="5"/><circle cx="38" cy="38" r="${r}" fill="none" stroke="rgba(255,255,255,.9)" stroke-width="5" stroke-linecap="round" stroke-dasharray="${cc * frac} ${cc}" transform="rotate(-90 38 38)"/></svg>`;
    })();
    return `<div class="device phone"><div class="screen lock theme-dark" data-id="lock">
      <div class="lock-date">${f(BUILT, { weekday: "long", month: "long", day: "numeric" })}</div>
      <div class="inline-w"><span style="display:inline-flex;align-items:center;gap:6px">${G.drop}<span>Rain ${inch(RN.event_total_in)} in · stopped ${ago(RN.last_rain_ms)} ago</span></span></div>
      <div class="clock">${devClock}</div>
      <div class="wrow">
        <div class="acc acc-r"><div style="font-size:12px;line-height:14px;font-weight:600;display:flex;gap:5px;align-items:center;font-family:-apple-system,system-ui,sans-serif"style="white-space:nowrap">Stopped ${ago(RN.last_rain_ms)} ago</div><div style="font-size:22px;line-height:26px;font-weight:300;margin-top:1px">${inch(RN.event_total_in)} <span style="font-size:12px">in</span></div>${curve.replace('width="134"', 'width="136"')}</div>
        <div class="acc acc-c">${ring}<div style="font-size:19px;line-height:20px;font-weight:300;position:relative">${inch(RN.event_total_in)}</div><div style="font-size:12px;line-height:14px;position:relative">in</div></div>
      </div>
      
      <div class="btn" style="left:46px"></div><div class="btn" style="right:46px"></div>
      ${status(devClock)}<div class="island"></div><div class="homebar" style="background:#fff"></div></div></div>`;
  }

  /* ---------- the board ---------- */
  const OLD_NOW = S.observed_at_ms + 65 * 60000, OFF_NOW = S.observed_at_ms + 41 * 60000; /* sample phone clocks */
  const fig = (device, cap, cw = 420) => `<figure class="fig" style="--cw:${cw}px">${device}<figcaption>${cap}</figcaption></figure>`;
  const board = document.getElementById("board");
  board.innerHTML = `
  <header><h1>Lookout for iOS: first release, prototype board</h1>
  <p>Throwaway HTML at true point size (1 css px = 1 pt). Values are read from the published snapshots for ${NAME} (built ${stamp(BUILT)} station time, schema ${S.schema_version}); nothing is a forecast. <b>Open:</b> the finding sentences (\"+12\u00b0 on usual for 10 pm\", \"Rain stopped 2 h 55 m ago\") are worded by this prototype, because snapshot v5 carries none; a native app would need Lookout to publish them (lookout-ios ADR-0002; raised on lookout#802). The snapshot's live widget view is <b>${S.widget_view}</b> and its feature is <b>${S.feature.kind}</b>. Lookout's colours and Lexend carry the content; SF Pro carries the system chrome.</p></header>

  <section class="section"><h2>iPhone, 393 x 852 pt</h2>
  <p class="lede">Overview as a single scroll: station name as the large title, Settings and the station menu in the nav bar, live line, now tile, the rain tile (rain leads while the last rain is within 3 hours), then sources. The mosaic is not in the first release.</p>
  <div class="row">
    ${fig(phoneOverview({ id: "ph-top" }), "<b>Overview, top, dark.</b> Large title, a gear for Settings and a pull-down station menu button in the nav bar. The hero fills the first screen; the rain tile starts at the fold. Station names show exactly as the station index spells them, as the web does.")}
    ${fig(phoneOverview({ id: "ph-mid", scroll: 330 }), "<b>Overview, scrolled to the rain tile.</b> The large title collapses to an inline title over a system material bar. <span class='q'>Release one ships the now tile, the rain tile and the temperature zoom. The mosaic comes after the first release and is not on the iPhone Overview.</span>")}
    ${fig(phoneOverview({ id: "ph-end", scroll: "end" }), "<b>Overview, scrolled to the end.</b> Sources footer once, method behind one fold, snapshot line last.")}
    ${fig(phoneOverview({ id: "ph-light", theme: "light" }), "<b>Overview, top, light.</b> Same screen, light twin of the tokens. <span class='q'>Open: follow the system appearance only, or offer a switch?</span>")}
  </div>
  <div class="row" style="margin-top:56px">
    ${fig(phoneOverview({ id: "ph-stale", stale: { nowMs: OLD_NOW } }), `<b>Stale snapshot, online.</b> The newest reading is older than the web's 15-minute line, so the live line takes the web's stale style: hollow dot, a hatched chip, "Stale: 1 h 5 m old". The app cannot tell whether Lookout stopped publishing or the station stopped reporting, and neither can the web. The tiles keep the snapshot's values; the rain tile says "stopped at" a time, because "ago" would count from the build. <span class="sample">sample</span> The phone's clock is set 1 h 5 m after the snapshot's last reading (${stamp(S.observed_at_ms)}); the reading is real. <span class='q'>Open for Lookout: the 15-minute rule exists only in web TypeScript (STALE_AFTER_MS in format.ts), not in the snapshot. Should the snapshot carry it, with the words?</span>`)}
    ${fig(phoneOverview({ id: "ph-offline", stale: { nowMs: OFF_NOW, offline: true } }), `<b>Offline, last saved snapshot.</b> The app draws the saved snapshot and says so under the live line; the age uses the same rule and words. Pull to refresh tries again. <span class="sample">sample</span> The phone's clock is set 41 m after the last reading. <span class='q'>Open: the web has no offline state (it shows "The dashboard could not be loaded" and Try again), so the offline line's wording is this prototype's. Under 15 minutes the line reads normally and only the offline line shows. Not drawn: a stale snapshot taken while it was raining still reads "Raining"; the age chip is the only cue.</span>`)}
    ${fig(phoneOverview({ id: "ph-ax", ax: true }), `<b>Large Dynamic Type, accessibility 3, top.</b> The hero number grows less than the text (scaled with the large title, capped), so high and low drop under it in a row. The finding and rain line grow with body text and wrap. Chart y-labels go; the now label stays. Nav bar buttons keep their 44 pt targets. <span class='q'>Open: is the number's cap right? Native Dynamic Type sizes are the system's; the sizes here are approximations.</span>`)}
    ${fig(phoneOverview({ id: "ph-ax-rain", ax: true, scroll: 1420 }), `<b>Large Dynamic Type, accessibility 3, rain tile.</b> The story sentence runs to several lines. The season line stacks, and each wet-hours meter becomes label, bar, value. The chart keeps its shape with larger labels.`)}
  </div>
  <div class="row" style="margin-top:56px">
    ${fig(phoneSettings({ id: "ph-set-ok", added: true, swipe: SAMPLE_SERVER }), `<b>Settings, servers added and one row swiped.</b> A sheet with Done, reached from the gear. "Lookout servers" lists each server visited: host, station count, a checkmark on the current one. Tap a row to switch; the Overview then shows that server's last station and its saved snapshot at once. The swiped row shows Delete (only the current server cannot be removed). Below, "Add server" took an address, read its station index and added it. The sheet sits over black here; on device the Overview recedes behind it. <span class="sample">sample</span> ${host(SAMPLE_SERVER)} and its 3 stations are made up; the default server's count is read from the snapshot.`)}
    ${fig(phoneSettings({ id: "ph-set-err", state: "err" }), `<b>Settings, add failed.</b> The check runs when the address is committed (Return). The error names the problem and the recovery, and the list stays exactly as it was. <span class="sample">sample</span> The mistyped address is made up.`)}
  </div>
  <div class="row" style="margin-top:56px">
    ${fig(phoneZoom(), "<b>Tile zoom, a native push.</b> Temperature, inline title, back button labelled with the parent title, edge swipe back. <span class='q'>Release one: temperature is the only zoom, with its windows and the whole record.</span>")}
    ${fig(phoneOverview({ id: "ph-menu", menu: true }), "<b>Station menu open.</b> Pull-down listing the current server's stations, current station checked, then a Server row with a chevron that opens the visited servers. Switching never needs Settings. <span class='q'>Open: switching stations reloads the Overview; does the last choice persist across launches?</span>")}
    ${fig(phoneOverview({ id: "ph-menu-server", menu: "server" }), "<b>Server submenu.</b> The Server row replaces the menu with the visited servers, host and station count, current checked; a back row returns. Picking one shows that server's last station and saved snapshot at once. <span class='sample'>sample</span> The second server is made up.")}
  </div></section>

  <section class="section" style="border-top:2px solid #6b7480;padding-top:28px;margin-top:96px"><h2 style="font-size:26px">After the first release: iPad and widgets</h2>
  <p class="lede">Not part of the first release, and not redrawn. Kept as drawn on Dec 11 so the decisions stay on the board. The first release is iPhone only.</p></section>

  <section class="section"><h2>iPad, 1194 x 834 pt landscape, 11 inch</h2>
  <p class="lede">The web's four-column desktop grid, translated: hero and rain tile share the first band, the mosaic fills two rows of four.</p>
  <div class="row">
    ${fig(ipadOverview(false), "<b>iPad Overview.</b> Station name is a title menu in the nav bar (iPad idiom). Hero and rain tile each span two of four columns.", 1194)}
    ${fig(ipadOverview(true), "<b>iPad tile zoom, shown as a form sheet over the dimmed grid</b> (not expanded in place like the web, not a push). Decided: a sheet. It keeps the grid in view, and a swipe down closes it.", 1194)}
  </div></section>

  <section class="section" id="widgets"><h2>Widgets and Lock Screen</h2>
  <p class="lede">Home Screen sizes at true size on a flat wallpaper: small 158 x 158, medium 338 x 158, large 338 x 354. Each shows the feature in one glance: number, short delta, mini chart, now in orange. The live view is rain_event; dry_spell and temperature_ranges are built from the snapshot's dry_spell, rain_tab and temperature_context fields. No sample values were needed.</p>
  <p class="lede"><b>After the first release: server and station per widget.</b> Decided Dec 11: the app keeps a list of visited servers, each with its own last station and saved snapshot. Each widget will be configured (Edit Widget) with a server from that list and a station, so one Home Screen can show stations from different servers. The configuration is not drawn.</p>
  <div class="row" style="margin-bottom:40px">
    ${fig(lockScreen(), `<b>Lock Screen, live view.</b> Inline, rectangular and circular accessory widgets for the rain_event view. Accessories draw in white only, so the orange now has no place here. <span class='q'>Open: the circular ring is the event total against a usual event (${inch(RN.event_total_in)} of ${inch(usualEvent)} in); is that comparison the snapshot's to make?</span>`)}
  </div>
  <div class="row" style="flex-direction:column;gap:40px">
    ${wallpanel("rain_event (live view)", rainWidget)}<figcaption>Rain event: total so far with how long ago it stopped; the event's accumulation curve ends in the now dot. Large adds earlier events and the season line. <span class="q">Decided: while it rains, the widget shows the rate and the total. That state is not drawn yet.</span></figcaption></figure>
    ${wallpanel("dry_spell", dryWidget)}<figcaption>Dry spell: the snapshot says 0 whole dry days, so it reads "No dry spell yet" with the last rain; a square a day. <span class="q">Deferred: whether a long spell needs its own state.</span></figcaption></figure>
    ${wallpanel("temperature_ranges", tempWidget)}<figcaption>Temperature ranges: now against today's usual band; medium and large draw the day against the usual band by hour. Large lists the windows' ranges.</figcaption></figure>
  </div></section>`;

  /* non-breaking spaces between numbers and units */
  const w = document.createTreeWalker(board, NodeFilter.SHOW_TEXT); const nodes = []; while (w.nextNode()) nodes.push(w.currentNode);
  nodes.forEach((n) => { n.nodeValue = n.nodeValue.replace(/(\d) (in|mph|inHg|kWh|h|m|d|min|am|pm|days)(?![A-Za-z])/g, "$1\u00a0$2").replace(/\b(h|d) (\d)/g, "$1\u00a0$2").replace(/(h|m|min|d|days) ago/g, "$1\u00a0ago"); });

  /* scroll positions */
  document.querySelectorAll(".screen[data-scroll]").forEach((s) => {
    const sc = s.querySelector(".scroll");
    const v = s.dataset.scroll;
    if (!v) return;
    const max = sc.scrollHeight - 852;
    sc.style.transform = `translateY(-${v === "end" ? max : Math.min(+v, max)}px)`;
  });
  document.body.dataset.ready = "1";
})();
