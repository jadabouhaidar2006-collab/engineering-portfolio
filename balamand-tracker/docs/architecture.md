# Architecture

```
┌─────────────── app/collector.py ───────────────┐
│ saved Edge login (Playwright)                  │
│   → moodle_pull.js inside a Moodle page        │
│   → build_snapshot() + syllabus facts          │
│   → app/snapshot.json                          │
└────────────────────────────────────────────────┘
          │ same file
   ┌──────┴───────┐
   ▼              ▼
 web/          app/dashboard.py
 (browser)     (Tkinter; Refresh runs the collector)
```

## Why a local collector instead of n8n

The first design ran the collector in n8n and served the snapshot on a webhook. It
was replaced on 2026-09-27 because it needed an always-on n8n server and a public
webhook URL, and there was no n8n instance available. A Python script on the same PC
needs neither: it writes one file, and both viewers read that file.

The trade-off: nothing updates while the PC is off. The collector runs when you
press Refresh or run the script. It could also run on a schedule with Windows Task
Scheduler, but that isn't set up.

## Why a saved browser login instead of a token

Moodle's normal app login swaps a username and password for a token. Balamand
students only sign in through Imail (Microsoft), so there is no Moodle password, and
uobmoodle has no Security keys page for students. A browser session is the one way
in. The collector drives Microsoft Edge with its own profile, you sign in there once with
`--login`, and later pulls run headless with that saved session.

## Where each piece of data comes from

| Data | Source | Changes during the term? |
|---|---|---|
| Instructor, schedule, room, credits, grade weights, guide links | Syllabi, written into `app/sample_snapshot.json` | Rarely |
| Which courses you're in, Moodle links | `core_course_get_enrolled_courses_by_timeline_classification` (in progress) | No |
| Files posted, and so each course's ink level | Each course page: resource, folder, URL and page activities | Yes |
| Due dates | `core_calendar_get_action_events_by_timesort` (things still to do) | Yes |
| Announcements | Each course's Announcements forum page | Yes |
| Midterm/final placeholders | Syllabi, dropped once Moodle's calendar lists the exam | Until dated |

## Failure behaviour

- If a pull fails (login expired, Moodle down, a page changed), nothing is written,
  and the previous `snapshot.json` stays as it was. The dashboard shows why.
- If Moodle doesn't list a course from the syllabus facts, that course keeps its
  facts and the snapshot's `errors` says so. Both viewers show it.
- The snapshot is written to a temporary file and then swapped in, so a viewer never
  reads a half-written file.

## Security notes

- The collector never sees your password: you type it into Microsoft's own sign-in
  page, in the window `--login` opens.
- The saved profile (`%LOCALAPPDATA%\balamand-tracker\browser-profile`) holds your
  sign-in cookies. It is outside the repo, so git and OneDrive never copy it. Delete
  it to sign the collector out.
- `app/snapshot.json` holds your personal course data and is git-ignored.
- Viewers escape all snapshot text and only link `http(s)` addresses, because some
  data will come from scraped pages.
- Windows' own TLS client (curl) reported Balamand's certificates as revoked on
  2026-09-27, while Chrome and Python connect normally. The certificates are in date.
  Don't turn certificate checks off; report it to Balamand IT if a pull ever refuses.
