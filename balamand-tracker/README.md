# Balamand Tracker

![The web view with sample data](../images/balamand-tracker.png)

One place for a semester at the University of Balamand: courses, grade weights,
what's due and Moodle announcements. The sample data links to study guides that are not in
this repository.

## How it works

```
collector.py ──drives a signed-in Edge (own profile)──> uobmoodle.balamand.edu.lb
      │ writes
      ▼
app/snapshot.json  ──read by──>  web view (browser)  and  dashboard.py (Tkinter)
```

Until the first pull, both viewers show `app/sample_snapshot.json`.
Details: [docs/architecture.md](docs/architecture.md).

## First-time setup

One install (it drives Microsoft Edge, which comes with Windows):

```
python -m pip install playwright
```

Then sign in once. An Edge window opens on the Imail sign-in:

```
cd balamand-tracker/app
python collector.py --login
```

Step by step, and what to do if it fails: [docs/moodle-setup.md](docs/moodle-setup.md).

## Everyday use

Run `open_tracker.pyw` in the `balamand-tracker` folder. It:

1. opens the web view right away with your last data,
2. pulls fresh data from Moodle in the background (the page updates itself within a
   minute),
3. asks to open the Imail sign-in window if you're not signed in yet or Microsoft
   has logged you out.

The small local server behind the page stops about 10 minutes after you close the tab.
It runs with `pythonw`, so no console window appears.

Other ways in:

- **Desktop app:** `python dashboard.py` in `app/`. **Refresh** pulls from Moodle.
- **Terminal:** `python collector.py` in `app/` (`--login` to sign in again).

## Tests

```
cd balamand-tracker/app
python -m unittest -v test_data_client test_collector
```

No Moodle account, browser or network needed: the tests use fake Moodle answers.

## Layout

```
balamand-tracker/
├── app/        collector.py + moodle_pull.js (Moodle → snapshot.json), dashboard.py (Tkinter),
│               data_client.py (read/write snapshot files), sample_snapshot.json
├── web/        browser viewer (index.html, style.css, tracker.js)
├── open_tracker.pyw   the launcher; tracker.ico is its icon
└── docs/       architecture, data contract, Moodle setup
```

## Not built yet

Grades and campus news are not connected yet.
