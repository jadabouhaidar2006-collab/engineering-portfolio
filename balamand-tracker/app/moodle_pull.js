// Runs inside a signed-in Moodle page (collector.py passes it to Playwright's page.evaluate).
// Returns Moodle's data in the same shapes its REST API uses, so collector.build_snapshot
// doesn't care whether the data came from a token or from a browser session.
async () => {
  // Only these two web-service functions are allowed from a browser session on uobmoodle;
  // everything else is read from the course pages themselves.
  async function call(methodname, args) {
    const url = `${M.cfg.wwwroot}/lib/ajax/service.php?sesskey=${M.cfg.sesskey}&info=${methodname}`;
    const response = await fetch(url, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify([{ index: 0, methodname, args }]),
    });
    const [answer] = await response.json();
    if (answer.error) throw new Error(`${methodname}: ${answer.exception?.message || answer.exception?.errorcode}`);
    return answer.data;
  }

  async function page(path) {
    const response = await fetch(`${M.cfg.wwwroot}${path}`);
    return new DOMParser().parseFromString(await response.text(), "text/html");
  }

  function activityName(li) {
    return (li.getAttribute("data-activityname")
      || li.querySelector("[data-activityname]")?.getAttribute("data-activityname")
      || li.querySelector(".activityname a, .instancename")?.textContent
      || "").trim().replace(/\s+/g, " ");
  }

  // Announcement rows: title from the discussion link, time from Moodle's timestamp attributes.
  function announcementRows(doc) {
    return [...doc.querySelectorAll("tr.discussion, [data-region='discussion-list-item']")].slice(0, 5).map(row => {
      const stamp = row.querySelector("[data-timestamp]")?.getAttribute("data-timestamp")
        || row.querySelector("time[datetime]")?.getAttribute("datetime");
      const created = stamp && /^\d+$/.test(stamp) ? Number(stamp) : (stamp ? Math.floor(Date.parse(stamp) / 1000) : null);
      return {
        subject: (row.querySelector("a[href*='discuss.php']")?.textContent || "").trim().replace(/\s+/g, " "),
        created: Number.isFinite(created) ? created : null,
      };
    }).filter(post => post.subject);
  }

  const now = Math.floor(Date.now() / 1000);
  const timeline = await call("core_course_get_enrolled_courses_by_timeline_classification",
    { classification: "inprogress", limit: 0, offset: 0, sort: "fullname" });
  const courses = timeline.courses.map(c => ({
    id: c.id, shortname: c.shortname, fullname: c.fullname, startdate: c.startdate, enddate: c.enddate,
  }));

  const calendar = await call("core_calendar_get_action_events_by_timesort", { timesortfrom: now, limitnum: 50 });
  const events = calendar.events.map(e => ({ name: e.name, timesort: e.timesort, course: { id: e.course?.id } }));

  const resources = [];
  const forums = [];
  const discussions = {};
  for (const course of courses) {
    const doc = await page(`/course/view.php?id=${course.id}`);
    let announcementsLink = null;
    for (const li of doc.querySelectorAll("li.activity")) {
      if (/modtype_(resource|folder|url|page)\b/.test(li.className)) {
        resources.push({ course: course.id, name: activityName(li) });
      }
      if (!announcementsLink && /modtype_forum\b/.test(li.className) && /announcement|news/i.test(activityName(li))) {
        announcementsLink = li.querySelector("a[href*='forum/view.php']")?.getAttribute("href");
      }
    }
    if (announcementsLink) {
      const forumId = Number(new URL(announcementsLink, location.href).searchParams.get("id"));
      forums.push({ id: forumId, course: course.id, type: "news" });
      const forumPage = new DOMParser().parseFromString(await (await fetch(announcementsLink)).text(), "text/html");
      discussions[forumId] = { discussions: announcementRows(forumPage) };
    }
  }

  return { courses, deadlines: { events }, files: { resources }, forums, discussions };
}
