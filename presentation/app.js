(function () {
  const slides = Array.from(document.querySelectorAll(".slide"));
  const total = slides.length;
  const dotStrip = document.getElementById("dot-strip");
  const counterEl = document.getElementById("slide-counter");
  const prevBtn = document.getElementById("btn-prev");
  const nextBtn = document.getElementById("btn-next");
  const overviewModal = document.getElementById("overview-modal");
  const overviewGrid = document.getElementById("overview-grid");
  const video = document.getElementById("demo-video");
  const videoSrc = document.getElementById("demo-video-src");

  let current = 0;

  // Support file:// fallback when opened directly without FastAPI server
  if (location.protocol === "file:" && videoSrc) {
    videoSrc.src = "demo_30s.mp4";
    video.load();
  }

  // Build scrubber dots and overview grid
  slides.forEach((s, idx) => {
    const dot = document.createElement("button");
    dot.type = "button";
    dot.className = "nav-dot" + (idx === 0 ? " active" : "");
    dot.title = `${idx + 1}. ${s.dataset.title || ""}`;
    dot.addEventListener("click", () => goTo(idx));
    dotStrip.appendChild(dot);

    const card = document.createElement("button");
    card.type = "button";
    card.className = "ov-card" + (idx === 0 ? " current" : "");
    card.innerHTML = `<div class="ov-num">Slide ${String(idx + 1).padStart(2, "0")}</div><div class="ov-title">${s.dataset.title || ""}</div>`;
    card.addEventListener("click", () => {
      goTo(idx);
      overviewModal.classList.add("hidden");
    });
    overviewGrid.appendChild(card);
  });

  function goTo(idx) {
    const target = Math.max(0, Math.min(total - 1, idx));
    if (current === 9 && target !== 9 && video && !video.paused) {
      video.pause();
    }
    slides[current].classList.remove("active");
    dotStrip.children[current].classList.remove("active");
    overviewGrid.children[current].classList.remove("current");

    current = target;
    slides[current].classList.add("active");
    dotStrip.children[current].classList.add("active");
    overviewGrid.children[current].classList.add("current");

    counterEl.textContent = `${String(current + 1).padStart(2, "0")} / ${total}`;
    prevBtn.disabled = current === 0;
    nextBtn.disabled = current === total - 1;
    location.hash = `#slide-${current + 1}`;
  }

  prevBtn.addEventListener("click", () => goTo(current - 1));
  nextBtn.addEventListener("click", () => goTo(current + 1));

  document.querySelectorAll("[data-jump]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const n = parseInt(btn.dataset.jump, 10) - 1;
      goTo(n);
      if (n === 9 && video) {
        video.play().catch(() => {});
      }
    });
  });

  document.getElementById("btn-overview").addEventListener("click", () => {
    overviewModal.classList.toggle("hidden");
  });
  document.getElementById("btn-close-overview").addEventListener("click", () => {
    overviewModal.classList.add("hidden");
  });
  document.getElementById("btn-fullscreen").addEventListener("click", () => {
    if (!document.fullscreenElement) {
      document.documentElement.requestFullscreen().catch(() => {});
    } else {
      document.exitFullscreen().catch(() => {});
    }
  });

  document.addEventListener("keydown", (e) => {
    if (["INPUT", "SELECT", "TEXTAREA"].includes(document.activeElement?.tagName)) return;
    if (e.key === "ArrowRight" || e.key === "PageDown") {
      goTo(current + 1);
    } else if (e.key === "ArrowLeft" || e.key === "PageUp") {
      goTo(current - 1);
    } else if (e.key === " " && document.activeElement !== video) {
      e.preventDefault();
      if (current === 9 && video) {
        video.paused ? video.play() : video.pause();
      } else {
        goTo(current + 1);
      }
    } else if (e.key.toLowerCase() === "g") {
      overviewModal.classList.toggle("hidden");
    } else if (e.key === "Escape") {
      overviewModal.classList.add("hidden");
    } else if (e.key.toLowerCase() === "f") {
      document.getElementById("btn-fullscreen").click();
    }
  });

  // Load initial hash
  const hashMatch = location.hash.match(/^#slide-(\d+)$/);
  if (hashMatch) {
    goTo(parseInt(hashMatch[1], 10) - 1);
  }

  // Slide 2: Interactive Mode Toggle
  const s2Map = {
    old: {
      q: "42",
      drop: "0%",
      html: `<h3>Exhaustive Baseline Questionnaire</h3><p>Asks all 42 symptom checks sequentially regardless of chief complaint, causing fatigue in routine consultations.</p><div class="chip-list"><span class="chip red">Unfiltered 42-Symptom Scan</span><span class="chip">Long Wait Time</span></div>`,
    },
    new: {
      q: "10–15",
      drop: "-70%",
      html: `<h3>Criteria-Driven Clinical Funnel</h3><p>Patient focus + red flags select only active <code>req</code> &amp; <code>maj</code> disease criteria, cutting interview burden by <strong>64–74%</strong> while preserving emergency sensitivity.</p><div class="chip-list"><span class="chip req">Focus Cluster 0–7</span><span class="chip">Active Rule-In / Out</span><span class="chip green">Hard Max 15 Qs</span></div>`,
    },
  };
  document.getElementById("s2-mode-pills").addEventListener("click", (e) => {
    const btn = e.target.closest("[data-mode]");
    if (!btn) return;
    e.currentTarget.querySelectorAll(".ipill").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active");
    const m = s2Map[btn.dataset.mode];
    document.getElementById("s2-q-num").textContent = m.q;
    document.getElementById("s2-drop").textContent = m.drop;
    document.getElementById("s2-detail-card").innerHTML = m.html;
  });

  // Slide 3: Architecture Module Inspector
  const s3Mods = {
    MEDDOMS: ["MEDDOMS.PRO — Shared Domains & Persistent Schemas", "Defines global predicates, symptom tokens, weighted criteria structures, and <code>kb</code> / <code>patdb</code> dynamic databases across modules."],
    MEDKB: ["MEDKB.PRO — Structured 42x32 Clinical Matrix", "Stores symptom descriptors, focus groups (0–7), weighted disease profiles (<code>req</code>/<code>maj</code>/<code>sup</code>), workups, and safety warnings."],
    MEDENG: ["MEDENG.PRO — Focus Selector & Inference Engine", "Runs 10–15 Q active-criteria questioning, <code>disease_gate</code> exclusions, <code>-3xW</code> hallmark penalties, demographic modifiers, and 8 drug rules."],
    MEDREC: ["MEDREC.PRO — Patient Registry & KB Export", "Persists consultations in <code>MEDPAT.DBA</code>, prints clinical <code>RPT*.TXT</code> summaries, and exports <code>KBEXP.TXT</code> for FastAPI."],
    MEDUI: ["MEDUI.PRO — 4-Window DOSBox TUI & Batch CLI", "Implements keyboard navigation plus headless CLI switches <code>-batch</code>, <code>-batchlog</code>, <code>-exportkb</code>, and <code>-delrec</code>."],
  };
  document.getElementById("s3-mod-pills").addEventListener("click", (e) => {
    const btn = e.target.closest("[data-mod]");
    if (!btn) return;
    e.currentTarget.querySelectorAll(".ipill").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active");
    const [h, p] = s3Mods[btn.dataset.mod];
    document.getElementById("s3-mod-info").innerHTML = `<h3>${h}</h3><p>${p}</p>`;
  });

  // Slide 4: KB Systems Explorer
  const s4Sys = {
    cardiac: ["Cardiac Emergency & Vascular Cluster", "Anchored by chest pressure, dyspnea, diaphoresis, syncope, and hypertension/cardiac modifiers.", ["ACS Heart Emergency [L1]", "Arrhythmia / HTN [L2]", "Anemia / Fatigue [L3]"]],
    respiratory: ["Pulmonary & Upper Airway Cluster", "Separates pneumonia, TB, asthma, COVID-19, bronchitis, flu, tonsillitis, and allergic rhinitis.", ["Pneumonia [L2]", "Pulmonary TB [L2]", "COVID-19 / Flu [L3]", "Allergic Rhinitis [L4]"]],
    fever: ["Febrile & Vector-Borne Infections", "Cross-checks endemic exposure, bleeding warnings, retro-orbital pain, and cyclic chills.", ["Severe Dengue [L1]", "Malaria [L2]", "Typhoid / Chikungunya [L3]"]],
    neuro: ["Neurologic & Red-Flag CNS Screening", "Immediate neck-stiffness and confusion red-flag escalation above outpatient headache care.", ["Meningitis [L1]", "Migraine [L3]", "Tension Headache [L4]"]],
    gi: ["Gastrointestinal & Hepatic Cluster", "Tracks cholera dehydration, appendicitis, jaundice hepatitis, gallstones, and GERD.", ["Cholera Dehydration [L1]", "Appendicitis [L1/L2]", "Hepatitis / GERD [L2–L4]"]],
    urinary: ["Renal, Pregnancy OB & Endocrine", "Flags pregnancy UTI urgency, flank-fever pyelonephritis, kidney stones, and diabetes signs.", ["Pregnant UTI [L1]", "Pyelonephritis [L2]", "Diabetes Screening [L3]"]],
  };
  document.getElementById("s4-sys-pills").addEventListener("click", (e) => {
    const btn = e.target.closest("[data-sys]");
    if (!btn) return;
    e.currentTarget.querySelectorAll(".ipill").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active");
    const [h, desc, tags] = s4Sys[btn.dataset.sys];
    document.getElementById("s4-sys-card").innerHTML = `<h3>${h}</h3><p>${desc}</p><div class="chip-list">${tags.map((t, i) => `<span class="chip ${i === 0 ? "req" : ""}">${t}</span>`).join("")}</div>`;
  });

  // Slide 5: Focus Selector Preview
  const s5Map = {
    focus_card: ["Chest & Heart", ["chest_pain (req)", "breath_short (maj)", "sweating (maj)", "palpitations (req)", "dizziness (maj)"]],
    focus_resp: ["Cough & Throat", ["cough (req)", "high_fever (maj)", "phlegm (maj)", "breath_short (maj)", "night_sweats (req)"]],
    focus_fever: ["Fever & Vector", ["high_fever (req)", "bleeding (req)", "eye_pain (maj)", "chills (maj)", "rash (maj)"]],
    focus_gi: ["Stomach & Liver", ["abdominal_pain (req)", "vomiting (maj)", "diarrhea (req)", "jaundice (req)", "thirst (maj)"]],
    focus_uri: ["Urinary & Thirst", ["urine_burning (req)", "flank_pain (req)", "fever (maj)", "thirst (req)", "freq_urination (maj)"]],
  };
  document.getElementById("s5-focus-pills").addEventListener("click", (e) => {
    const btn = e.target.closest("[data-focus]");
    if (!btn) return;
    e.currentTarget.querySelectorAll(".ipill").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active");
    const [name, syms] = s5Map[btn.dataset.focus];
    document.getElementById("s5-focus-card").innerHTML = `<h3>Active [req] &amp; [maj] Screening &mdash; ${name}</h3><div class="chip-list">${syms.map((x, i) => `<span class="chip ${i < 2 ? "req" : ""}">${x}</span>`).join("")}</div>`;
  });

  // Slide 6: Confidence & Gate Inspector
  const s6Map = {
    high: ["HIGH Confidence Differential", "Requires weighted score <strong>&ge; 75%</strong> plus <strong>every</strong> required hallmark (<code>req</code>) confirmed positive, adjusted for age, pregnancy, and risk factors."],
    mod: ["MODERATE Confidence Differential", "Weighted score between <strong>52% and 74%</strong> (or &ge;75% with a pending required item). Advises focused clinical workup."],
    pen: ["Absent Hallmark Penalty (-3 &times; W)", "Explicitly answering <code>No</code> to a required hallmark subtracts <code>3 &times; W</code>, preventing false positives on partially overlapping syndromes."],
    gate: ["Hard Clinical Gate Exclusion", "<code>disease_gate/1</code> blocks conditions whose pathophysiologic prerequisites are missing (e.g., ACS ruled out without chest pain + risk/associated sign)."],
  };
  document.getElementById("s6-band-pills").addEventListener("click", (e) => {
    const btn = e.target.closest("[data-band]");
    if (!btn) return;
    e.currentTarget.querySelectorAll(".ipill").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active");
    const [h, p] = s6Map[btn.dataset.band];
    document.getElementById("s6-band-card").innerHTML = `<h3>${h}</h3><p>${p}</p>`;
  });

  // Slide 7: Triage Level Switcher
  const s7Map = {
    l1: ["LEVEL 1 &mdash; Immediate Hospital Emergency", "Triggered by ACS chest pain, meningitis neck stiffness, dengue bleeding, or pregnant UTI emergency.", ["No Aspirin/NSAIDs in Dengue", "Avoid Decongestants in Cardiac/HTN", "Pregnancy OB Safe Guard"]],
    l2: ["LEVEL 2 &mdash; Urgent Care Within 24 Hours", "Activated for suspected pulmonary TB, malaria, acute pyelonephritis, jaundice hepatitis, or asthma flare.", ["Sputum AFB Isolation Guard", "Urgent Lab CBC / Urinalysis", "Renal NSAID Caution"]],
    l3: ["LEVEL 3 &mdash; Outpatient Physician Visit (2–3 Days)", "Used for uncomplicated COVID-19, seasonal flu, bacterial tonsillitis, or diabetes screening workups.", ["Pediatric Aspirin Warning", "Hydration & Isolation Advice", "Glycemic Lab Panel"]],
    l4: ["LEVEL 4 &mdash; Guided Self-Care &amp; Watchlist", "For benign self-limiting presentations such as afebrile allergic rhinitis or mild viral URI with no red flags.", ["Symptom Escalation Return Advice", "Avoid Unnecessary Antibiotics"]],
  };
  document.getElementById("s7-tiers").addEventListener("click", (e) => {
    const tile = e.target.closest("[data-tier]");
    if (!tile) return;
    e.currentTarget.querySelectorAll(".triage-tile").forEach((t) => t.classList.remove("active"));
    tile.classList.add("active");
    const [h, p, tags] = s7Map[tile.dataset.tier];
    document.getElementById("s7-detail").innerHTML = `<h3>${h}</h3><p>${p}</p><div class="chip-list">${tags.map((x, i) => `<span class="chip ${i === 0 ? "red" : "amber"}">${x}</span>`).join("")}</div>`;
  });

  // Slide 8 & 9 Image Tab Switchers
  function wireImageTabs(tabGroupId, imgId) {
    const group = document.getElementById(tabGroupId);
    const img = document.getElementById(imgId);
    if (!group || !img) return;
    group.addEventListener("click", (e) => {
      const btn = e.target.closest("[data-img]");
      if (!btn) return;
      group.querySelectorAll(".ipill").forEach((b) => b.classList.remove("active"));
      btn.classList.add("active");
      const name = btn.dataset.img;
      img.onerror = () => {
        img.onerror = null;
        img.src = `assets/${name}`;
      };
      img.src = location.protocol === "file:" ? `assets/${name}` : `/pres-static/assets/${name}`;
    });
  }
  wireImageTabs("s8-dos-tabs", "s8-dos-img");
  wireImageTabs("s9-web-tabs", "s9-web-img");

  // Slide 10: Video Streaming Controls & Live HTTP 206 Probe
  const chapBar = document.getElementById("video-chapters");
  const statusTxt = document.getElementById("stream-status-txt");
  const speedBtn = document.getElementById("btn-vid-speed");
  const speeds = [1.0, 1.5, 2.0];
  let speedIdx = 0;

  if (chapBar && video) {
    chapBar.addEventListener("click", (e) => {
      const btn = e.target.closest("[data-seek]");
      if (!btn) return;
      video.currentTime = parseFloat(btn.dataset.seek);
      video.play().catch(() => {});
    });

    video.addEventListener("timeupdate", () => {
      const t = video.currentTime;
      const chapIndex = Math.min(4, Math.floor(t / 6));
      Array.from(chapBar.children).forEach((b, i) => b.classList.toggle("active", i === chapIndex));
    });

    document.getElementById("btn-vid-play").addEventListener("click", () => {
      video.paused ? video.play().catch(() => {}) : video.pause();
    });

    speedBtn.addEventListener("click", () => {
      speedIdx = (speedIdx + 1) % speeds.length;
      video.playbackRate = speeds[speedIdx];
      speedBtn.textContent = `${speeds[speedIdx].toFixed(1)}x`;
    });

    document.getElementById("btn-probe-206").addEventListener("click", async () => {
      if (location.protocol === "file:") {
        statusTxt.textContent = "Offline file:// mode (Run RUN_PRESENTATION.BAT for HTTP 206 streaming)";
        return;
      }
      try {
        const res = await fetch("/api/video/demo.mp4", { headers: { Range: "bytes=0-65535" } });
        const cr = res.headers.get("Content-Range") || "none";
        statusTxt.textContent = `HTTP ${res.status} Partial Content | Content-Range: ${cr}`;
      } catch (err) {
        statusTxt.textContent = `Stream probe failed: ${err.message}`;
      }
    });
  }

  // Slide 11: Live Interactive Sandbox (calls real POST /api/evaluate)
  const sbSymptoms = [
    ["chest_pain", "Chest Pain"],
    ["breath_short", "Short Breath"],
    ["sweating", "Cold Sweats"],
    ["dizziness", "Dizziness"],
    ["nausea", "Nausea"],
    ["high_fever", "High Fever"],
    ["bleeding", "Bleeding"],
    ["rash", "Skin Rash"],
    ["eye_pain", "Eye Pain"],
    ["cough", "Cough"],
    ["night_sweats", "Night Sweats"],
    ["weight_loss", "Weight Loss"],
    ["hemoptysis", "Coughing Blood"],
  ];

  const sbPresets = {
    acs: { age: 58, sex: "M", dur: "lt24h", risks: ["cardiac", "hypertension"], syms: ["chest_pain", "breath_short", "sweating", "dizziness", "nausea"] },
    dengue: { age: 27, sex: "F", dur: "d1_3", risks: ["travel_endemic"], syms: ["high_fever", "bleeding", "rash", "eye_pain", "nausea"] },
    tb: { age: 42, sex: "M", dur: "gt14d", risks: ["smoker"], syms: ["cough", "night_sweats", "weight_loss", "hemoptysis", "high_fever"] },
  };

  let activePreset = "acs";
  const selectedSyms = new Set(sbPresets.acs.syms);
  const symGrid = document.getElementById("sb-sym-grid");

  function renderSymPills() {
    symGrid.innerHTML = "";
    sbSymptoms.forEach(([code, label]) => {
      const b = document.createElement("button");
      b.type = "button";
      b.className = "sym-pill" + (selectedSyms.has(code) ? " selected" : "");
      b.textContent = label;
      b.addEventListener("click", () => {
        selectedSyms.has(code) ? selectedSyms.delete(code) : selectedSyms.add(code);
        renderSymPills();
      });
      symGrid.appendChild(b);
    });
  }
  renderSymPills();

  document.getElementById("s11-presets").addEventListener("click", (e) => {
    const btn = e.target.closest("[data-preset]");
    if (!btn) return;
    e.currentTarget.querySelectorAll(".ipill").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active");
    activePreset = btn.dataset.preset;
    const p = sbPresets[activePreset];
    document.getElementById("sb-age").value = p.age;
    document.getElementById("sb-sex").value = p.sex;
    document.getElementById("sb-dur").value = p.dur;
    selectedSyms.clear();
    p.syms.forEach((s) => selectedSyms.add(s));
    renderSymPills();
  });

  document.getElementById("btn-sb-run").addEventListener("click", async () => {
    const status = document.getElementById("sb-status");
    if (location.protocol === "file:") {
      status.textContent = "Start RUN_PRESENTATION.BAT to evaluate via live MEDCHECK.EXE.";
      return;
    }
    status.textContent = "Running Turbo Prolog MEDCHECK.EXE...";
    const answers = {};
    sbSymptoms.forEach(([code]) => {
      answers[code] = selectedSyms.has(code) ? "yes" : "no";
    });
    if (answers.high_fever === "yes") answers.fever = "yes";

    try {
      const res = await fetch("/api/evaluate", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          name: "SlideDemo",
          age: parseInt(document.getElementById("sb-age").value || "45", 10),
          sex: document.getElementById("sb-sex").value,
          pregnant: "N",
          duration: document.getElementById("sb-dur").value,
          onset: activePreset === "tb" ? "gradual" : "sudden",
          risks: sbPresets[activePreset]?.risks || [],
          answers,
          save_record: false,
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.detail || "Evaluation failed");

      const banner = document.getElementById("sb-banner");
      const lvl = data.triage?.level || 3;
      banner.className = `result-banner l${lvl}`;
      document.getElementById("sb-triage-lvl").textContent = data.triage?.label || `LEVEL ${lvl}`;
      const top = data.differentials?.[0];
      document.getElementById("sb-top-score").textContent = top ? `${top.score}% (${top.confidence})` : "";

      const diffsEl = document.getElementById("sb-diffs");
      diffsEl.innerHTML = (data.differentials || []).slice(0, 3).map((d) => `
        <div class="diff-bar-row">
          <div class="diff-bar-head"><span>${d.name} [${d.code}]</span><span>${d.score}% &bull; ${d.confidence}</span></div>
          <div class="diff-track"><div class="diff-fill" style="width:${d.score}%"></div></div>
        </div>
      `).join("") || `<p style="font-size:13px;color:var(--slate)">No candidate crossed clinical gates.</p>`;

      const alerts = [...(data.red_flags || []), ...(data.safety_alerts || [])];
      document.getElementById("sb-alerts").textContent = alerts.length ? alerts.slice(0, 2).join(" | ") : (data.triage?.action || "Complete.");
      status.textContent = "Verified live by MEDCHECK.EXE";
    } catch (err) {
      status.textContent = `Error: ${err.message}`;
    }
  });
})();
