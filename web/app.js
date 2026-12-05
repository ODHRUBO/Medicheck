const state = {
  kb: null,
  records: [],
  intake: {
    name: "Patient",
    age: 30,
    sex: "M",
    pregnant: "N",
    duration: "d1_3",
    onset: "gradual",
    risks: [],
    focuses: ["focus_general"],
    saveRecord: true,
  },
  answers: {},
  historyStack: [],
  askedCount: 0,
  shownAlerts: [],
  currentQuestion: null,
};

const PRESETS = {
  acs: {
    name: "Rahim Uddin",
    age: 58,
    sex: "M",
    pregnant: "N",
    duration: "lt24h",
    onset: "sudden",
    risks: ["cardiac", "smoker", "hypertension"],
    focuses: ["focus_cardiac"],
    answers: { chest_pain: "yes", breath_short: "yes", sweating: "yes", nausea: "yes", dizziness: "yes", fever: "no" },
  },
  dengue: {
    name: "Tanvir Hasan",
    age: 26,
    sex: "M",
    pregnant: "N",
    duration: "d4_14",
    onset: "gradual",
    risks: ["travel_endemic"],
    focuses: ["focus_fever", "focus_skin"],
    answers: { high_fever: "yes", fever: "yes", eye_pain: "yes", joint_pain: "yes", body_ache: "yes", rash: "yes", bleeding: "yes", abdominal_pain: "yes", vomiting: "yes" },
  },
  tb: {
    name: "Karim Mia",
    age: 42,
    sex: "M",
    pregnant: "N",
    duration: "gt14d",
    onset: "gradual",
    risks: ["smoker"],
    focuses: ["focus_resp"],
    answers: { cough: "yes", phlegm: "yes", hemoptysis: "yes", weight_loss: "yes", night_sweats: "yes", fever: "yes", appetite_loss: "yes", fatigue: "yes" },
  },
  pyelo: {
    name: "Rina Begum",
    age: 29,
    sex: "F",
    pregnant: "N",
    duration: "d1_3",
    onset: "sudden",
    risks: [],
    focuses: ["focus_urinary"],
    answers: { fever: "yes", high_fever: "yes", flank_pain: "yes", urine_burning: "yes", urine_frequent: "yes", chills: "yes", nausea: "yes", vomiting: "yes" },
  },
  allergy: {
    name: "Tariq Mahmud",
    age: 24,
    sex: "M",
    pregnant: "N",
    duration: "gt14d",
    onset: "gradual",
    risks: [],
    focuses: ["focus_resp"],
    answers: { sneezing: "yes", runny_nose: "yes", red_eyes: "yes", headache: "yes", fever: "no", high_fever: "no" },
  },
};

function esc(s) {
  return String(s ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

async function apiJson(url, options = {}) {
  const res = await fetch(url, {
    headers: { "Content-Type": "application/json" },
    ...options,
  });
  if (!res.ok) {
    const err = await res.text();
    throw new Error(err || `HTTP ${res.status}`);
  }
  return res.json();
}

function setActiveTab(tabName) {
  document.querySelectorAll(".nav-tab").forEach((btn) => {
    btn.classList.toggle("active", btn.dataset.tab === tabName);
  });
  document.querySelectorAll(".tab-panel").forEach((p) => {
    p.classList.toggle("active", p.id === `tab-${tabName}`);
  });
  if (tabName === "records") loadRecords();
}

function setStage(stepNum) {
  [1, 2, 3].forEach((n) => {
    document.getElementById(`stage-${n}`).classList.toggle("active", n === stepNum);
    const stepEl = document.querySelector(`.step[data-step="${n}"]`);
    stepEl.classList.toggle("active", n === stepNum);
    stepEl.classList.toggle("done", n < stepNum);
  });
}

function setupSegmented(groupId, onChange) {
  const grp = document.getElementById(groupId);
  grp.addEventListener("click", (e) => {
    const btn = e.target.closest(".seg-btn");
    if (!btn) return;
    grp.querySelectorAll(".seg-btn").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active");
    onChange(btn.dataset.val);
  });
}

function updatePregVisibility() {
  const age = Number(document.getElementById("pat-age").value || 0);
  const show = state.intake.sex === "F" && age >= 12 && age <= 55;
  document.getElementById("preg-field").classList.toggle("hidden", !show);
  if (!show) state.intake.pregnant = "N";
}

function renderFocusCards() {
  const grid = document.getElementById("focus-grid");
  const metas = state.kb.focus_meta || [];
  grid.innerHTML = metas
    .map((m) => {
      const active = state.intake.focuses.includes(m.id) ? "active" : "";
      return `
        <button type="button" class="focus-card ${active}" data-focus="${esc(m.id)}">
          <div class="focus-title">${esc(m.title)}</div>
          <div class="focus-desc">${esc(m.desc)}</div>
        </button>`;
    })
    .join("");
}

function toggleFocus(fid) {
  if (fid === "focus_general") {
    state.intake.focuses = ["focus_general"];
  } else {
    let cur = state.intake.focuses.filter((x) => x !== "focus_general");
    if (cur.includes(fid)) {
      cur = cur.filter((x) => x !== fid);
    } else {
      cur.push(fid);
    }
    state.intake.focuses = cur.length ? cur : ["focus_general"];
  }
  renderFocusCards();
}

function syncIntakeFromDom() {
  state.intake.name = document.getElementById("pat-name").value.trim() || "Patient";
  const ageVal = Math.max(0, Math.min(120, Number(document.getElementById("pat-age").value || 30)));
  state.intake.age = ageVal;
  state.intake.saveRecord = document.getElementById("save-record-chk").checked;
}

async function startInterview() {
  syncIntakeFromDom();
  state.answers = {};
  state.historyStack = [];
  state.askedCount = 0;
  state.shownAlerts = [];
  setStage(2);
  await fetchNextQuestion();
}

async function fetchNextQuestion() {
  const data = await apiJson("/api/interview/next", {
    method: "POST",
    body: JSON.stringify({
      focuses: state.intake.focuses,
      answers: state.answers,
      asked_count: state.askedCount,
      shown_alerts: state.shownAlerts,
    }),
  });

  renderPositiveChips(data.positive_syms || []);

  if (data.early_alert && !state.shownAlerts.includes(data.early_alert.key)) {
    state.shownAlerts.push(data.early_alert.key);
    showEmergencyModal(data.early_alert.message);
  }

  if (data.done || !data.question) {
    await runTurboPrologEvaluation();
    return;
  }

  state.currentQuestion = data.question;
  const qNum = state.askedCount + 1;
  document.getElementById("q-phase-tag").textContent = data.question.phase_tag;
  document.getElementById("q-system-tag").textContent = data.question.system;
  document.getElementById("q-counter").textContent = `Question ${qNum} of max ${data.max_questions}`;
  document.getElementById("q-progress-fill").style.width = `${Math.round((qNum / data.max_questions) * 100)}%`;
  document.getElementById("q-prompt").textContent = data.question.prompt;

  document.getElementById("why-hint").textContent = data.question.why.hint;
  document.getElementById("why-role").textContent = data.question.why.red_flag_role;
  document.getElementById("why-conds").innerHTML = (data.question.why.conditions || [])
    .map((c) => `<span>${esc(c)}</span>`)
    .join("");
  document.getElementById("why-drawer").classList.add("hidden");
  document.getElementById("btn-undo-q").disabled = state.historyStack.length === 0;
}

function renderPositiveChips(syms) {
  const el = document.getElementById("pos-chips");
  if (!syms.length) {
    el.innerHTML = '<span class="muted">None yet</span>';
    return;
  }
  el.innerHTML = syms.map((s) => `<span class="chip">${esc(s)}</span>`).join("");
}

async function submitAnswer(ansVal) {
  if (!state.currentQuestion) return;
  const sym = state.currentQuestion.sym;
  state.historyStack.push(sym);
  state.answers[sym] = ansVal;
  state.askedCount += 1;
  await fetchNextQuestion();
}

async function undoLastQuestion() {
  if (!state.historyStack.length) return;
  const lastSym = state.historyStack.pop();
  delete state.answers[lastSym];
  state.askedCount = Math.max(0, state.askedCount - 1);
  await fetchNextQuestion();
}

function showEmergencyModal(msg) {
  document.getElementById("emerg-modal-msg").textContent = msg;
  document.getElementById("emerg-modal").classList.remove("hidden");
}

async function runTurboPrologEvaluation() {
  setStage(3);
  document.getElementById("eval-loading").classList.remove("hidden");
  document.getElementById("eval-content").classList.add("hidden");

  try {
    const res = await apiJson("/api/evaluate", {
      method: "POST",
      body: JSON.stringify({
        name: state.intake.name,
        age: state.intake.age,
        sex: state.intake.sex,
        pregnant: state.intake.pregnant,
        duration: state.intake.duration,
        onset: state.intake.onset,
        risks: state.intake.risks,
        answers: state.answers,
        save_record: state.intake.saveRecord,
      }),
    });
    renderResults(res);
    if (state.intake.saveRecord) loadRecords();
  } catch (err) {
    alert("Turbo Prolog evaluation failed: " + err.message);
    setStage(1);
  }
}

function renderResults(res) {
  document.getElementById("eval-loading").classList.add("hidden");
  document.getElementById("eval-content").classList.remove("hidden");

  const banner = document.getElementById("res-triage-banner");
  banner.className = `triage-banner triage-lvl-${res.triage.level}`;
  document.getElementById("res-triage-kicker").textContent = `TURBO PROLOG TRIAGE LEVEL ${res.triage.level}`;
  document.getElementById("res-triage-label").textContent = res.triage.label;
  document.getElementById("res-triage-action").textContent = res.triage.action;

  const recBadge = document.getElementById("res-record-badge");
  if (res.record_id) {
    recBadge.textContent = `Saved Record #${res.record_id} (MEDPAT.DBA)`;
    recBadge.classList.remove("hidden");
  } else {
    recBadge.classList.add("hidden");
  }

  const p = res.patient;
  const risks = p.risks.length ? p.risks.join(", ") : "None";
  const pos = res.positives.length ? res.positives.join(", ") : "None";
  document.getElementById("res-patient-summary").innerHTML = `
    <strong>Patient:</strong> ${esc(p.name)} (${p.age}y / ${p.sex}${p.pregnant === "Y" ? " / Pregnant" : ""}) &nbsp;|&nbsp;
    <strong>Duration:</strong> ${esc(p.duration)} &nbsp;|&nbsp;
    <strong>Onset:</strong> ${esc(p.onset)} &nbsp;|&nbsp;
    <strong>Risks:</strong> ${esc(risks)}<br/>
    <strong>Positive Symptoms:</strong> ${esc(pos)}
  `;

  const rfEl = document.getElementById("res-red-flags");
  rfEl.innerHTML = res.red_flags.length
    ? res.red_flags.map((m) => `<li>${esc(m)}</li>`).join("")
    : '<li class="subtle">No emergency red-flag alerts triggered.</li>';

  const saEl = document.getElementById("res-safety-alerts");
  saEl.innerHTML = res.safety_alerts.length
    ? res.safety_alerts.map((m) => `<li>${esc(m)}</li>`).join("")
    : '<li class="subtle">No specific medication contraindication alerts triggered.</li>';

  document.getElementById("res-excluded-note").textContent =
    `${res.excluded_count} conditions excluded by clinical gates / thresholds`;

  const diffsEl = document.getElementById("res-differentials");
  if (!res.differentials.length) {
    diffsEl.innerHTML = `
      <div class="card">
        <h3>No specific condition met clinical threshold</h3>
        <p class="subtle">Symptoms appear nonspecific or early. Monitor closely and consult a physician if symptoms persist or worsen.</p>
      </div>`;
  } else {
    diffsEl.innerHTML = res.differentials
      .map((d) => {
        const matchedChips = d.matched
          .map((m) => `<span class="chip ${m.includes("(req)") ? "chip-req" : ""}">+ ${esc(m)}</span>`)
          .join("");
        const missingChips = d.missing
          .map((m) => `<span class="chip chip-miss">- ${esc(m)}</span>`)
          .join("");
        const modChip = d.modifiers ? `<span class="chip chip-miss">Modifiers: ${esc(d.modifiers)}</span>` : "";
        return `
          <article class="diff-card">
            <div class="diff-top">
              <div>
                <span class="diff-title">${d.rank}. ${esc(d.name)}</span>
                <span class="diff-code">${esc(d.code)}</span>
                <span class="acuity-pill ac-${esc(d.acuity)}">${esc(d.acuity)}</span>
              </div>
              <div class="diff-score-box">
                <div class="score-bar"><div style="width:${d.score}%"></div></div>
                <span class="score-num">${d.score}%</span>
                <span class="conf-badge conf-${esc(d.confidence)}">${esc(d.confidence)}</span>
              </div>
            </div>
            <div class="diff-tags">${matchedChips}${missingChips}${modChip}</div>
            <div class="diff-meta-grid">
              <div><div class="meta-lbl">Recommended Workup</div><div>${esc(d.workup)}</div></div>
              <div><div class="meta-lbl">Clinical Guidance</div><div>${esc(d.guidance)}</div></div>
              <div><div class="meta-lbl">Safety Caution</div><div>${esc(d.caution)}</div></div>
            </div>
          </article>`;
      })
      .join("");
  }

  document.getElementById("res-raw-report").textContent = res.raw_report || "";
  document.getElementById("res-raw-report").classList.add("hidden");
}

function syncDomFromIntake() {
  document.getElementById("pat-name").value = state.intake.name;
  document.getElementById("pat-age").value = state.intake.age;
  document.querySelectorAll("#sex-group .seg-btn").forEach((b) => b.classList.toggle("active", b.dataset.val === state.intake.sex));
  document.querySelectorAll("#preg-group .seg-btn").forEach((b) => b.classList.toggle("active", b.dataset.val === state.intake.pregnant));
  document.querySelectorAll("#dur-group .seg-btn").forEach((b) => b.classList.toggle("active", b.dataset.val === state.intake.duration));
  document.querySelectorAll("#onset-group .seg-btn").forEach((b) => b.classList.toggle("active", b.dataset.val === state.intake.onset));
  document.querySelectorAll("#risk-pills .toggle-pill").forEach((b) => b.classList.toggle("active", state.intake.risks.includes(b.dataset.risk)));
  updatePregVisibility();
}

async function runPreset(key) {
  const p = PRESETS[key];
  if (!p) return;
  state.intake = {
    ...p,
    risks: [...p.risks],
    focuses: [...p.focuses],
    saveRecord: document.getElementById("save-record-chk").checked,
  };
  state.answers = { ...p.answers };
  syncDomFromIntake();
  renderFocusCards();
  await runTurboPrologEvaluation();
}

async function loadRecords() {
  const data = await apiJson("/api/records");
  state.records = data.records || [];
  document.getElementById("rec-count-badge").textContent = state.records.length;
  renderRecordsTable();
}

function renderRecordsTable() {
  const q = (document.getElementById("rec-search").value || "").toLowerCase().trim();
  const rows = state.records.filter((r) => {
    if (!q) return true;
    return (
      r.name.toLowerCase().includes(q) ||
      r.top_condition.toLowerCase().includes(q) ||
      r.triage.toLowerCase().includes(q) ||
      String(r.id).includes(q)
    );
  });

  const tbody = document.getElementById("records-tbody");
  if (!rows.length) {
    tbody.innerHTML = '<tr><td colspan="7" class="subtle">No consultation records found in MEDPAT.DBA.</td></tr>';
    return;
  }

  tbody.innerHTML = rows
    .map(
      (r) => `
      <tr>
        <td><strong>#${r.id}</strong></td>
        <td>${esc(r.date)}<br/><span class="subtle">${esc(r.time)}</span></td>
        <td>${esc(r.name)}<br/><span class="subtle">${r.age}y / ${esc(r.sex)} / ${esc(r.duration)}</span></td>
        <td><strong>${esc(r.triage)}</strong></td>
        <td>${esc(r.top_condition)} (${r.top_score}%)</td>
        <td>${r.positives.map((s) => `<span class="chip">${esc(s)}</span>`).join(" ")}</td>
        <td class="no-print">
          <button type="button" class="btn btn-outline" onclick="viewRecord(${r.id})">Report</button>
          <button type="button" class="btn btn-ghost" onclick="deleteRecord(${r.id})">Delete</button>
        </td>
      </tr>`
    )
    .join("");
}

window.viewRecord = async function (recId) {
  const res = await fetch(`/api/records/${recId}/report`);
  if (!res.ok) return;
  const txt = await res.text();
  document.getElementById("modal-rpt-title").textContent = `Archived Consultation #${recId}`;
  document.getElementById("modal-rpt-body").textContent = txt;
  document.getElementById("report-modal").classList.remove("hidden");
};

window.deleteRecord = async function (recId) {
  if (!confirm(`Delete saved consultation #${recId} from MEDPAT.DBA?`)) return;
  await apiJson(`/api/records/${recId}`, { method: "DELETE" });
  await loadRecords();
};

function renderKb() {
  const q = (document.getElementById("kb-search").value || "").toLowerCase().trim();
  const ac = document.getElementById("kb-acuity-filter").value;
  const items = (state.kb.diseases || []).filter((d) => {
    if (ac !== "all" && d.acuity !== ac) return false;
    if (!q) return true;
    const symMatch = d.symptoms.some((s) => s.sym.toLowerCase().includes(q));
    return (
      d.name.toLowerCase().includes(q) ||
      d.code.toLowerCase().includes(q) ||
      d.category.toLowerCase().includes(q) ||
      symMatch
    );
  });

  document.getElementById("kb-list").innerHTML = items
    .map((d) => {
      const tags = d.symptoms
        .map((s) => `<span class="chip ${s.role === "req" ? "chip-req" : ""}">${esc(s.role)}:${esc(s.sym)}(${s.weight})</span>`)
        .join(" ");
      return `
        <div class="kb-card">
          <div class="row-between">
            <h4>[${esc(d.code)}] ${esc(d.name)}</h4>
            <span class="acuity-pill ac-${esc(d.acuity)}">${esc(d.acuity)}</span>
          </div>
          <div class="subtle" style="margin-bottom:8px;">Category: ${esc(d.category)} &bull; Min Score: ${d.min_pct}%</div>
          <div style="display:flex;flex-wrap:wrap;gap:5px;margin-bottom:10px;">${tags}</div>
          <div class="subtle"><strong>Workup:</strong> ${esc(d.workup)}</div>
          <div class="subtle"><strong>Caution:</strong> ${esc(d.contra)}</div>
        </div>`;
    })
    .join("");
}

async function init() {
  const [health, kb] = await Promise.all([apiJson("/api/health"), apiJson("/api/kb")]);
  state.kb = kb;

  document.getElementById("kb-count-badge").textContent = health.disease_count;
  document.getElementById("rec-count-badge").textContent = health.saved_records;
  document.getElementById("engine-status-text").textContent =
    `Turbo Prolog 2.0 • ${health.disease_count} Diseases / ${health.symptom_count} Symptoms`;

  renderFocusCards();
  renderKb();

  document.querySelectorAll(".nav-tab").forEach((btn) => {
    btn.addEventListener("click", () => setActiveTab(btn.dataset.tab));
  });

  document.getElementById("focus-grid").addEventListener("click", (e) => {
    const card = e.target.closest(".focus-card");
    if (card) toggleFocus(card.dataset.focus);
  });

  setupSegmented("sex-group", (v) => {
    state.intake.sex = v;
    updatePregVisibility();
  });
  setupSegmented("preg-group", (v) => (state.intake.pregnant = v));
  setupSegmented("dur-group", (v) => (state.intake.duration = v));
  setupSegmented("onset-group", (v) => (state.intake.onset = v));
  document.getElementById("pat-age").addEventListener("input", updatePregVisibility);

  document.getElementById("risk-pills").addEventListener("click", (e) => {
    const btn = e.target.closest(".toggle-pill");
    if (!btn) return;
    btn.classList.toggle("active");
    const r = btn.dataset.risk;
    if (btn.classList.contains("active")) {
      if (!state.intake.risks.includes(r)) state.intake.risks.push(r);
    } else {
      state.intake.risks = state.intake.risks.filter((x) => x !== r);
    }
  });

  document.querySelectorAll(".chip-btn[data-preset]").forEach((btn) => {
    btn.addEventListener("click", () => runPreset(btn.dataset.preset));
  });

  document.getElementById("btn-start-interview").addEventListener("click", startInterview);
  document.querySelectorAll(".ans-btn").forEach((btn) => {
    btn.addEventListener("click", () => submitAnswer(btn.dataset.ans));
  });

  document.getElementById("btn-why-toggle").addEventListener("click", () => {
    document.getElementById("why-drawer").classList.toggle("hidden");
  });
  document.getElementById("btn-undo-q").addEventListener("click", undoLastQuestion);
  document.getElementById("btn-finish-early").addEventListener("click", runTurboPrologEvaluation);
  document.getElementById("btn-new-check").addEventListener("click", () => setStage(1));
  document.getElementById("btn-print-report").addEventListener("click", () => window.print());
  document.getElementById("btn-toggle-raw").addEventListener("click", () => {
    document.getElementById("res-raw-report").classList.toggle("hidden");
  });

  document.getElementById("btn-emerg-jump").addEventListener("click", () => {
    document.getElementById("emerg-modal").classList.add("hidden");
    runTurboPrologEvaluation();
  });
  document.getElementById("btn-emerg-continue").addEventListener("click", () => {
    document.getElementById("emerg-modal").classList.add("hidden");
  });

  document.getElementById("btn-close-rpt").addEventListener("click", () => {
    document.getElementById("report-modal").classList.add("hidden");
  });

  document.getElementById("rec-search").addEventListener("input", renderRecordsTable);
  document.getElementById("btn-refresh-records").addEventListener("click", loadRecords);
  document.getElementById("kb-search").addEventListener("input", renderKb);
  document.getElementById("kb-acuity-filter").addEventListener("change", renderKb);

  document.addEventListener("keydown", (e) => {
    if (!document.getElementById("stage-2").classList.contains("active")) return;
    if (!document.getElementById("emerg-modal").classList.contains("hidden")) return;
    const k = e.key.toLowerCase();
    if (k === "y") submitAnswer("yes");
    else if (k === "n") submitAnswer("no");
    else if (k === "u") submitAnswer("unk");
    else if (k === "?") document.getElementById("why-drawer").classList.toggle("hidden");
    else if (k === "q") runTurboPrologEvaluation();
  });
}

init().catch((err) => {
  document.getElementById("engine-status-text").textContent = "Engine Error";
  console.error(err);
});
