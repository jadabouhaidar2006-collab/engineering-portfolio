// Web view of the Balamand Tracker. Reads the same files as dashboard.py:
// snapshot.json from the last Moodle pull, otherwise the bundled sample.
const LIVE_URL = "../app/snapshot.json";
const SAMPLE_URL = "../app/sample_snapshot.json";

const STATUS_LABEL = {
  guide: "Guide ready",
  posted: "Material posted",
  syllabus: "Syllabus only",
  empty: "Nothing posted",
};

const NUMBER_WORDS = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"];

// Snapshot text will eventually come from scraped web pages, so it is escaped
// before going into innerHTML to stop any HTML in it from running.
function esc(value) {
  return String(value ?? "").replace(/[&<>"']/g, ch => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
  })[ch]);
}

// Escaping doesn't stop a "javascript:" link, so scraped links must be plain web addresses.
function safeUrl(url) {
  return /^https?:\/\//i.test(url ?? "") ? url : null;
}

function inkVar(code) {
  return `--ink: var(--ink-${esc(code)}, var(--text-3))`;
}

function splitCode(code) {
  const match = /^([A-Z]+)(\d+)$/.exec(code);
  return match ? [match[1], match[2]] : [code, ""];
}

// Guide paths in the snapshot are relative to the repo root; this page lives two folders down.
function guideHref(path) {
  return "../../" + path.split("/").map(encodeURIComponent).join("/");
}

// Date-only strings ("2026-10-03") show the day; strings with a time ("2026-10-03T23:59") add it.
function formatDate(iso) {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return iso;
  const day = date.toLocaleDateString("en-GB", { weekday: "short", day: "numeric", month: "short" });
  if (!String(iso).includes("T")) return day;
  return `${day}, ${date.toLocaleTimeString("en-GB", { hour: "2-digit", minute: "2-digit" })}`;
}

function countWord(n) {
  return NUMBER_WORDS[n] ?? String(n);
}

const SOURCE_NOTE = {
  live: "",
  sample: " / sample data, Moodle not pulled yet",
};

function renderHero(snapshot, source) {
  const courses = snapshot.courses ?? [];
  const ready = courses.filter(c => c.status === "guide").length;
  const empty = courses.filter(c => c.status === "empty").length;

  if (snapshot.semester?.faculty) {
    document.getElementById("faculty").textContent = snapshot.semester.faculty;
  }

  let lede = `${countWord(ready)} of your ${countWord(courses.length).toLowerCase()} courses have enough on Moodle to study from.`;
  if (empty > 0) {
    lede += ` ${countWord(empty)} ${empty === 1 ? "hasn't" : "haven't"} posted a single file.`;
  }
  document.getElementById("lede").textContent = lede;

  const stamp = snapshot.last_updated
    ? `Last pulled ${formatDate(snapshot.last_updated)} from Moodle`
    : "Not pulled from Moodle yet";
  document.getElementById("stamp").textContent = stamp + SOURCE_NOTE[source];
  document.getElementById("source").textContent = source === "live"
    ? "Reads app/snapshot.json. Press Refresh in dashboard.py (or run collector.py) to pull again."
    : "Reads app/sample_snapshot.json until collector.py has pulled from Moodle once.";

  document.getElementById("colorbar").innerHTML = courses.map(c => `
    <a class="swatch" href="#c-${esc(c.code)}" style="${inkVar(c.code)}"
       title="${esc(c.code)}: ${esc(STATUS_LABEL[c.status] ?? c.status)}">
      <span class="chip fill-${esc(c.status)}"></span>
      <span>${esc(c.code)}</span>
    </a>`).join("");
}

// Dated items first, soonest at the top; undated ones keep their snapshot order after them.
function sortDeadlines(deadlines) {
  return [...deadlines].sort((a, b) => {
    if (a.due && b.due) return a.due.localeCompare(b.due);
    if (a.due) return -1;
    if (b.due) return 1;
    return 0;
  });
}

function renderPlate(snapshot) {
  const list = document.getElementById("plate");
  const deadlines = sortDeadlines(snapshot.moodle?.deadlines ?? []);

  if (deadlines.length === 0) {
    list.innerHTML = `<li><span></span><span></span><span class="task">Nothing due. Check back after the next Moodle pull.</span></li>`;
    return;
  }

  // When nothing has a date, say so once instead of repeating it on every row.
  const anyDated = deadlines.some(d => d.due);
  document.getElementById("plate-sub").hidden = anyDated;

  list.innerHTML = deadlines.map(d => `
    <li style="${inkVar(d.course)}">
      <span class="dot" aria-hidden="true"></span>
      <span class="code">${esc(d.course)}</span>
      <span class="task">${esc(d.task)}</span>
      ${anyDated ? `<span class="due ${d.due ? "has-date" : ""}">${d.due ? esc(formatDate(d.due)) : "No date yet"}</span>` : ""}
    </li>`).join("");
}

function renderWeights(assessment) {
  if (!assessment?.length) return "";
  const summary = assessment.map(a => `${a.item} ${a.weight}%`).join(", ");
  return `
    <dl class="weights" aria-label="Grade breakdown: ${esc(summary)}">
      ${assessment.map(a => `
        <dt>${esc(a.item)}</dt>
        <dd class="track"><div class="bar" style="width:${Number(a.weight) || 0}%" title="${esc(a.item)}: ${esc(a.weight)}% of the grade"></div></dd>
        <dd class="pct">${esc(a.weight)}%</dd>`).join("")}
    </dl>`;
}

function renderFacts(course) {
  const facts = [
    course.instructor,
    course.schedule,
    course.room,
    // Non-breaking space keeps "1 credit" on one line without blocking wraps elsewhere.
    course.credits ? `${course.credits}\u00a0${course.credits === 1 ? "credit" : "credits"}` : null,
  ].filter(Boolean);
  if (facts.length === 0) return "";
  return `<p class="facts">${facts.map(f => `<span>${esc(f)}</span>`).join("")}</p>`;
}

function renderCourse(course) {
  const [letters, digits] = splitCode(course.code);
  const action = course.guide
    ? `<a class="open" href="${esc(guideHref(course.guide))}">Open ${course.code === "CPEN310" ? "lab reference" : "study guide"}<span class="visually-hidden"> for ${esc(course.title)}</span></a>`
    : `<span class="state">${esc(STATUS_LABEL[course.status] ?? course.status)}${course.files ? ` / ${course.files} ${course.files === 1 ? "file" : "files"}` : ""}</span>`;

  return `
    <article class="course" id="c-${esc(course.code)}" style="${inkVar(course.code)}">
      <div class="slug fill-${esc(course.status)}" aria-hidden="true">${esc(letters)}<br>${esc(digits)}</div>
      <div>
        <h3><span class="visually-hidden">${esc(course.code)}: </span>${esc(course.title)}</h3>
        ${renderFacts(course)}
        <p class="covered">${esc(course.covered)}</p>
        ${safeUrl(course.moodle_url) ? `<p class="moodle"><a href="${esc(course.moodle_url)}" target="_blank" rel="noopener">Course page on Moodle</a></p>` : ""}
        ${course.note ? `<p class="note">${esc(course.note)}</p>` : ""}
        ${renderWeights(course.assessment)}
      </div>
      ${action}
    </article>`;
}

function renderCourses(snapshot) {
  document.getElementById("courses").innerHTML = (snapshot.courses ?? []).map(renderCourse).join("");
}

function renderGrades(snapshot) {
  const grades = snapshot.grades ?? [];
  const box = document.getElementById("grades");
  if (grades.length === 0) {
    box.innerHTML = `<p class="empty">No Fall grades published yet. They show up here once SIS posts them.</p>`;
    return;
  }
  box.innerHTML = `
    ${snapshot.gpa ? `<p class="gpa">GPA ${esc(snapshot.gpa)}</p>` : ""}
    <ul class="list">${grades.map(g => `
      <li><strong>${esc(g.course)}</strong> ${esc(g.title)} <span class="meta">/ ${esc(g.grade)} / ${esc(g.credits)} cr</span></li>`).join("")}
    </ul>`;
}

function renderNews(snapshot) {
  const news = snapshot.news ?? [];
  const box = document.getElementById("news");
  if (news.length === 0) {
    box.innerHTML = `<p class="empty">No news pulled yet. Items from balamand.edu.lb land here once the collector reaches the site.</p>`;
    return;
  }
  box.innerHTML = `<ul class="list">${news.map(n => `
    <li>
      ${safeUrl(n.link)
        ? `<a href="${esc(n.link)}" target="_blank" rel="noopener"><strong>${esc(n.title)}</strong></a>`
        : `<strong>${esc(n.title)}</strong>`}
      <div class="meta">${esc(formatDate(n.date))}</div>
      ${n.summary ? `<div>${esc(n.summary)}</div>` : ""}
    </li>`).join("")}</ul>`;
}

function renderAnnouncements(snapshot) {
  const posts = snapshot.moodle?.announcements ?? [];
  const box = document.getElementById("announcements");
  if (posts.length === 0) {
    box.innerHTML = `<p class="empty">No announcements yet. Posts from your courses' Announcements boards show up here.</p>`;
    return;
  }
  box.innerHTML = `<ul class="list">${posts.map(p => `
    <li style="${inkVar(p.course)}">
      <strong>${esc(p.title)}</strong>
      <div class="meta">${esc(p.course)} / ${esc(formatDate(p.date))}</div>
    </li>`).join("")}</ul>`;
}

function renderNotes(snapshot) {
  const errors = snapshot.errors ?? [];
  document.getElementById("notes").textContent = errors.length
    ? `Last pull had problems: ${errors.join("; ")}`
    : "";
}

function renderLoadError() {
  const lede = document.getElementById("lede");
  lede.textContent = "";
  lede.insertAdjacentHTML("afterend", `
    <div class="load-error">
      The tracker couldn't read its data file. Browsers block that when the page is opened
      straight from disk. Open it with the <strong>Balamand Tracker</strong> shortcut in the
      balamand-tracker folder instead.
    </div>`);
}

async function fetchJson(url) {
  const response = await fetch(url, { cache: "no-store" });
  if (!response.ok) throw new Error(`HTTP ${response.status} for ${url}`);
  return response.json();
}

// Same order as dashboard.py: the last Moodle pull, or the sample if there hasn't been one.
async function loadSnapshot() {
  try {
    return { snapshot: await fetchJson(LIVE_URL), source: "live" };
  } catch {
    return { snapshot: await fetchJson(SAMPLE_URL), source: "sample" };
  }
}

function render(snapshot, source) {
  renderHero(snapshot, source);
  renderPlate(snapshot);
  renderCourses(snapshot);
  renderGrades(snapshot);
  renderNews(snapshot);
  renderAnnouncements(snapshot);
  renderNotes(snapshot);
}

// The shortcut opens this page first and pulls from Moodle afterwards, so check once a
// minute and redraw when a newer pull has landed.
let shownUpdate = null;

async function redrawIfNewer() {
  try {
    const snapshot = await fetchJson(LIVE_URL);
    if (snapshot.last_updated !== shownUpdate) {
      shownUpdate = snapshot.last_updated;
      render(snapshot, "live");
    }
  } catch {
    // No pull yet, or the server has stopped: keep what's on screen.
  }
}

async function main() {
  try {
    const { snapshot, source } = await loadSnapshot();
    shownUpdate = source === "live" ? snapshot.last_updated : null;
    render(snapshot, source);
    setInterval(redrawIfNewer, 60 * 1000);
  } catch (error) {
    console.error(error);
    renderLoadError();
  }
}

main();
