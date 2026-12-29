"""Pulls this semester's data from Moodle and writes app/snapshot.json.

First time:  python collector.py --login   (a browser window opens; sign in with Imail)
After that:  python collector.py           (or the Refresh button in dashboard.py)

Balamand students sign in through Imail (Microsoft), which gives no Moodle password
or app token. So the collector drives Microsoft Edge with its own saved profile: you sign
in once, and later pulls reuse that login in the background.
"""
import argparse
import html
import json
import os
import re
import time
from datetime import datetime, timezone
from pathlib import Path

import data_client

# The Fall 2026-27 courses live on uobmoodle; moodle.balamand.edu.lb is the old site.
MOODLE = "https://uobmoodle.balamand.edu.lb/moodle"
HERE = Path(__file__).parent
# The syllabus facts Moodle doesn't know: instructors, times, grade weights, guides.
FACTS_PATH = HERE / "sample_snapshot.json"
SNAPSHOT_PATH = HERE / "snapshot.json"
PULL_SCRIPT = HERE / "moodle_pull.js"
# The saved login (cookies) stays in AppData: not in git, and not synced by OneDrive.
PROFILE_DIR = Path(os.environ.get("LOCALAPPDATA", Path.home())) / "balamand-tracker" / "browser-profile"
DAY = 24 * 60 * 60


class MoodleError(Exception):
    """The pull couldn't finish: login expired, or Moodle refused a request."""


# ---------- talking to Moodle through a browser ----------

def signed_in(url):
    return url.startswith(MOODLE) and "/login/" not in url


def open_browser(playwright, visible):
    try:
        # Microsoft Edge ships with Windows and keeps itself updated, so nothing extra to
        # download. PROFILE_DIR keeps this separate from your normal Edge profile.
        browser = playwright.chromium.launch_persistent_context(
            str(PROFILE_DIR), channel="msedge", headless=not visible)
    except Exception as exc:  # Playwright raises its own error types; show them plainly.
        raise MoodleError(f"Couldn't start the browser ({exc}). Is another pull still running?")
    # uobmoodle takes ~10 s to answer, so allow more than Playwright's default 30 s.
    browser.set_default_timeout(60 * 1000)
    return browser


def open_moodle(page, path="/my/"):
    # One of Moodle's scripts often never finishes loading, so the page's "load" event
    # never fires. The HTML being ready is enough: M.cfg is set there.
    page.goto(f"{MOODLE}{path}", wait_until="domcontentloaded")


def login():
    """Open a visible window on the Imail sign-in and wait (up to 10 minutes) for you."""
    from playwright.sync_api import sync_playwright, TimeoutError as PlaywrightTimeout
    PROFILE_DIR.mkdir(parents=True, exist_ok=True)
    with sync_playwright() as playwright:
        browser = open_browser(playwright, visible=True)
        page = browser.pages[0] if browser.pages else browser.new_page()
        open_moodle(page)
        if not signed_in(page.url):
            # Click Imail Connect for you, so the window opens straight on Microsoft's sign-in.
            page.get_by_role("link", name="Imail Connect").click()
            print("Sign in with your Imail account in the window that just opened...")
            try:
                page.wait_for_url(signed_in, timeout=10 * 60 * 1000, wait_until="domcontentloaded")
            except PlaywrightTimeout:
                browser.close()
                raise MoodleError("Timed out waiting for the sign-in. Run --login again.")
        browser.close()
    print("Signed in. The login is saved for later pulls.")


def pull_from_moodle():
    """Run moodle_pull.js inside a signed-in Moodle page and return its answers."""
    from playwright.sync_api import sync_playwright, Error as PlaywrightError, TimeoutError as PlaywrightTimeout
    with sync_playwright() as playwright:
        browser = open_browser(playwright, visible=False)
        try:
            page = browser.pages[0] if browser.pages else browser.new_page()
            open_moodle(page)
            if not signed_in(page.url):
                # Microsoft usually still remembers you, so this finishes with no password.
                page.get_by_role("link", name="Imail Connect").click()
                try:
                    page.wait_for_url(signed_in, timeout=45 * 1000, wait_until="domcontentloaded")
                except PlaywrightTimeout:
                    raise MoodleError("Your Moodle login expired. Run:  python collector.py --login")
            return page.evaluate(PULL_SCRIPT.read_text(encoding="utf-8"))
        except PlaywrightError as exc:
            raise MoodleError(f"Moodle pull failed: {exc}")
        finally:
            browser.close()


# ---------- turning Moodle's answers into the snapshot ----------

def course_code(text):
    match = re.search(r"([A-Z]{3,4})\s*-?\s*(\d{3})", text or "", re.IGNORECASE)
    return match.group(1).upper() + match.group(2) if match else None


def code_of(course):
    return course_code(course.get("shortname")) or course_code(course.get("fullname")) or course.get("shortname")


def local_time(unix_seconds):
    # The PC runs on Beirut time, so its local clock is the time Moodle shows you.
    return datetime.fromtimestamp(unix_seconds).strftime("%Y-%m-%dT%H:%M")


def is_current(course, now):
    """Moodle lists every course you were ever in; keep this semester's."""
    ends = course.get("enddate") or float("inf")
    return ends > now and (course.get("startdate") or 0) < now + 30 * DAY


def material_status(file_count):
    if file_count == 0:
        return "empty"
    if file_count == 1:
        return "syllabus"
    return "posted"


def describe_material(files):
    if not files:
        return "Nothing on the Moodle page yet."
    if len(files) == 1:
        return f"One file so far: {files[0]}."
    return f"{len(files)} files posted, including {', '.join(files[:3])}."


def course_url(course_id):
    return f"{MOODLE}/course/view.php?id={course_id}"


def build_courses(facts, current, code_by_id, files_by_code, errors, moodle_answered):
    courses = []
    for fact in facts["courses"]:
        match = next((c for c in current if code_by_id[c["id"]] == fact["code"]), None)
        if match is None:
            if moodle_answered:
                errors.append(f"moodle: {fact['code']} is not in your Moodle course list")
            courses.append({**fact, "moodle_url": None})
            continue
        files = files_by_code.get(fact["code"], [])
        live = {"files": len(files), "moodle_url": course_url(match["id"])}
        if fact["guide"]:
            # A course with a written study guide keeps its hand-written summary.
            courses.append({**fact, **live})
        else:
            courses.append({**fact, **live, "status": material_status(len(files)),
                            "covered": describe_material(files)})

    known = {c["code"] for c in facts["courses"]}
    for mc in current:
        code = code_by_id[mc["id"]]
        if code in known:
            continue
        files = files_by_code.get(code, [])
        courses.append({
            "code": code, "title": html.unescape(mc["fullname"]), "instructor": None, "schedule": None,
            "room": None, "credits": None, "office_hours": None,
            "status": material_status(len(files)), "files": len(files),
            "covered": describe_material(files), "note": None, "assessment": [], "guide": None,
            "moodle_url": course_url(mc["id"]),
        })
    return courses


def build_deadlines(facts, deadlines_answer, code_by_id):
    events = (deadlines_answer or {}).get("events", [])
    deadlines = [{
        "course": code_by_id.get((e.get("course") or {}).get("id")) or course_code((e.get("course") or {}).get("shortname")) or "",
        "task": e["name"],
        "due": local_time(e["timesort"]),
    } for e in events]
    # Exams are rarely on the Moodle calendar, so keep the syllabus ones until Moodle lists them.
    for item in facts["moodle"]["deadlines"]:
        exam = re.search(r"midterm|final", item["task"], re.IGNORECASE)
        if not exam:
            continue
        listed = any(d["course"] == item["course"] and exam.group(0).lower() in d["task"].lower()
                     for d in deadlines)
        if not listed:
            deadlines.append(item)
    return deadlines


def build_announcements(answers, code_by_id):
    posts = []
    for forum in answers.get("forums") or []:
        answer = answers.get("discussions", {}).get(forum["id"]) or {}
        for d in answer.get("discussions", []):
            when = d.get("created") or d.get("timemodified") or 0
            posts.append((when, {"course": code_by_id.get(forum["course"], ""),
                                 "title": d.get("subject") or d.get("name"),
                                 "date": local_time(when)[:10] if when else None}))
    # sort() is stable, so posts with no timestamp keep the order Moodle listed them in.
    posts.sort(key=lambda pair: pair[0], reverse=True)
    return [post for _, post in posts[:8]]


def build_snapshot(facts, answers, errors, now):
    moodle_courses = [c for c in answers.get("courses") or [] if "id" in c]
    fact_codes = {c["code"] for c in facts["courses"]}
    current = [c for c in moodle_courses if code_of(c) in fact_codes or is_current(c, now)]
    code_by_id = {c["id"]: code_of(c) for c in current}

    files_by_code = {}
    for resource in (answers.get("files") or {}).get("resources", []):
        code = code_by_id.get(resource["course"])
        if code:
            files_by_code.setdefault(code, []).append(resource["name"])

    return {
        "last_updated": datetime.fromtimestamp(now, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "semester": facts["semester"],
        "gpa": None,
        "grades": [],
        "news": [],
        "courses": build_courses(facts, current, code_by_id, files_by_code, errors, bool(moodle_courses)),
        "moodle": {
            # Moodle sends names HTML-escaped ("&amp;"); the viewers escape text themselves.
            "courses": [{"name": html.unescape(c["fullname"]), "link": course_url(c["id"])} for c in current],
            "deadlines": build_deadlines(facts, answers.get("deadlines"), code_by_id),
            "announcements": build_announcements(answers, code_by_id),
        },
        "errors": errors,
    }


# ---------- entry points ----------

def collect(pull=pull_from_moodle):
    """Pull from Moodle, write snapshot.json, and return the snapshot.

    If the pull fails, nothing is written, so the last good snapshot stays on screen.
    """
    facts = json.loads(FACTS_PATH.read_text(encoding="utf-8"))
    now = int(time.time())
    answers = pull()
    snapshot = build_snapshot(facts, answers, [], now)
    data_client.write_json(SNAPSHOT_PATH, snapshot)
    return snapshot


def main():
    parser = argparse.ArgumentParser(description="Pull Balamand Moodle data into snapshot.json")
    parser.add_argument("--login", action="store_true", help="sign in once in a visible browser window")
    args = parser.parse_args()
    try:
        if args.login:
            login()
        snapshot = collect()
    except ImportError:
        print("Playwright is missing. Install it with:  python -m pip install playwright")
        raise SystemExit(1)
    except MoodleError as exc:
        # Expected problems (login expired, Moodle down) get a plain message, not a traceback.
        print(f"Stopped: {exc}")
        raise SystemExit(1)
    print(f"Wrote {SNAPSHOT_PATH.name}: {len(snapshot['courses'])} courses, "
          f"{len(snapshot['moodle']['deadlines'])} deadlines, "
          f"{len(snapshot['moodle']['announcements'])} announcements.")
    for error in snapshot["errors"]:
        print("  problem:", error)


if __name__ == "__main__":
    main()
