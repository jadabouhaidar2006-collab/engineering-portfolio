# Connecting Moodle

Checked on 2026-09-27:

- The Fall 2026-27 courses are on **https://uobmoodle.balamand.edu.lb/moodle**.
  `moodle.balamand.edu.lb` is an older site; your account there has no courses.
- Students sign in only through **Imail Connect** (Microsoft). That means there's
  no Moodle password and no **Security keys** page, so Moodle's app-token login
  can't be used.

So the collector drives its own browser. You sign in once, and it keeps that login
in a private profile at `%LOCALAPPDATA%\balamand-tracker\browser-profile`. That
folder is outside the repo, so git and OneDrive never see it.

## 1. Install Playwright (once)

```
python -m pip install playwright
```

It drives Microsoft Edge, which comes with Windows, so there's no browser to download.

## 2. Sign in once

```
cd balamand-tracker/app
python collector.py --login
```

An Edge window opens and clicks **Imail Connect** for you. Sign in like you
normally do; on this PC Edge signed in by itself with your Windows account.
The window closes by itself once you reach your dashboard, and the first pull
runs:

```
Signed in. The login is saved for later pulls.
Wrote snapshot.json: 8 courses, 4 deadlines, 0 announcements.
```

## 3. Everyday pulls

- **Refresh** in `dashboard.py`, or `python collector.py`. No window opens; it takes
  a few seconds.
- If Microsoft has logged you out, the pull stops with
  `Your Moodle login expired` and your last snapshot stays as it was. Run
  `--login` again.

## What a pull reads

Only two web-service calls are allowed from a browser session on uobmoodle:
enrolled courses and upcoming deadlines. File lists and announcements are read
from each course page, the same pages you see. Everything is read-only.
`moodle_pull.js` holds that part; `collector.py` turns the result into the snapshot.

## If something goes wrong

| Message | Meaning | Fix |
|---|---|---|
| `Playwright is missing` | Step 1 skipped | Install Playwright |
| `Your Moodle login expired` | Microsoft logged you out | `python collector.py --login` |
| `Timed out waiting for the sign-in` | The window was left for 5 minutes | Run `--login` again |
| `Couldn't start the browser` | Another pull is still running, or its window is open | Close it and retry |
| `moodle: CPEN314 is not in your Moodle course list` | Moodle doesn't list that course as in progress | Check the course on uobmoodle |

## Security

The profile folder holds your Moodle and Microsoft sign-in cookies, which give the
same access as being logged in. Don't copy it anywhere or share it. To sign the
collector out completely, delete that folder.

## Changing semester

Edit the `semester` and `courses` entries in `app/sample_snapshot.json`
(instructors, schedules, weights, guide paths). The collector reads those facts on
every pull.
