# Data contract

The snapshot is the one interface between the collector and the viewers.
`app/sample_snapshot.json` is a complete, valid example; `app/collector.py` writes the
live version to `app/snapshot.json`.

```json
{
  "last_updated": "2026-09-27T10:57:00.000Z",
  "semester": { "name": "Fall 2026-27", "faculty": "Faculty of Engineering" },
  "gpa": null,
  "grades": [ { "course": "ELEN341", "title": "Telecommunications", "grade": "A-", "credits": 3 } ],
  "news": [ { "title": "...", "date": "2026-09-26", "link": "https://...", "summary": "..." } ],
  "courses": [
    {
      "code": "ELEN341",
      "title": "Telecommunications",
      "instructor": "Instructor A",
      "schedule": "Mon & Wed 12:30-14:00",
      "room": "ECB05",
      "credits": 3,
      "office_hours": "Fri 11:00-13:00, EC 205",
      "status": "guide",
      "files": 7,
      "covered": "What the posted material covers so far.",
      "note": "Something worth checking, or null.",
      "assessment": [ { "item": "Midterm", "weight": 40 } ],
      "guide": "Fall Sem 26-27/ELEN341/ELEN341_Study_Guide.html",
      "moodle_url": "https://moodle.balamand.edu.lb/moodle/course/view.php?id=123"
    }
  ],
  "moodle": {
    "courses": [ { "name": "Telecommunications", "link": "https://..." } ],
    "deadlines": [ { "course": "CPEN310", "task": "Lab 3 report is due", "due": "2026-10-03T23:59" } ],
    "announcements": [ { "course": "CPEN310", "title": "Lab moved to EC-107", "date": "2026-09-26" } ]
  },
  "errors": [ "moodle: CPEN314 is not in your Moodle course list" ]
}
```

## Field rules

- **`last_updated`**: ISO-8601 UTC, set when the collector builds the snapshot.
- **`gpa`, `due`, `room`, `instructor`, ...**: `null` when nothing is published yet.
  Viewers show "not published yet" / "no date posted"; nothing is invented.
- **`due`**: local (Beirut) wall-clock time without an offset (`"2026-10-03T23:59"`),
  so both viewers show the same local time with no timezone maths.
- **`status`**: how much the course has put on Moodle:
  - `guide`: a study guide exists in this repo
  - `posted`: 2 or more files
  - `syllabus`: exactly 1 file, usually the syllabus
  - `empty`: nothing

  The web view shows these as ink levels: solid, dense dots, sparse dots, dashed outline.
- **`guide`**: path relative to the repo root, or `null`.
- **`moodle_url`**: optional; missing in the sample, filled in by the collector.
- **`errors`**: one short line per failed source. Partial data beats no data.

## Changing semester

Edit the `semester` and `courses` facts in `app/sample_snapshot.json` (instructors,
schedules, weights, guide paths). The collector reads those facts on every pull.
