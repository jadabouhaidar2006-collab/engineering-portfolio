import json
import tempfile
import unittest
from datetime import datetime
from pathlib import Path
from unittest import mock

import collector

FACTS = json.loads(Path(__file__).with_name("sample_snapshot.json").read_text(encoding="utf-8"))
NOW = 1790000000  # a fixed "now" so date filtering is repeatable
DAY = 86400


def moodle_course(course_id, shortname, fullname, start=NOW - 30 * DAY, end=0):
    return {"id": course_id, "shortname": shortname, "fullname": fullname, "startdate": start, "enddate": end}


def happy_answers():
    return {
        "site": {"userid": 42},
        "courses": [
            moodle_course(101, "ELEN341_F26", "Telecommunications", end=NOW + 90 * DAY),
            moodle_course(102, "CPEN310-S3", "Cybersecurity Lab"),
            moodle_course(103, "CPEN 305", "Microcontrollers Lab"),
            moodle_course(104, "CPEN324", "PLC"),
            moodle_course(90, "SUST229", "Sustainable Development", start=NOW - 300 * DAY, end=NOW - 100 * DAY),
        ],
        "deadlines": {"events": [
            {"name": "Lab 3 is due", "timesort": NOW + 5 * DAY, "course": {"id": 102}},
            {"name": "Midterm exam opens", "timesort": NOW + 20 * DAY, "course": {"id": 101}},
        ]},
        "files": {"resources": [
            {"course": 103, "name": "Syllabus"},
            {"course": 103, "name": "Lab 1 sheet"},
            {"course": 103, "name": "Lab 2 sheet"},
            {"course": 101, "name": "Chapter 3"},
            {"course": 90, "name": "Old course file"},
        ]},
        "forums": [{"id": 7, "course": 102, "type": "news"}, {"id": 8, "course": 102, "type": "general"}],
        "discussions": {7: {"discussions": [
            {"subject": "Welcome", "created": NOW - 20 * DAY},
            {"subject": "Lab moved to EC-107", "created": NOW - 2 * DAY},
        ]}},
    }


def build(answers, errors=None):
    # "errors or []" would replace an empty list the caller passed in, so check for None.
    return collector.build_snapshot(FACTS, answers, errors if errors is not None else [], NOW)


class TestBuildSnapshot(unittest.TestCase):
    def test_keeps_this_semesters_courses_only(self):
        snap = build(happy_answers())
        self.assertEqual(len(snap["courses"]), len(FACTS["courses"]))
        self.assertIsNone(snap["gpa"])

    def test_courses_without_guide_use_live_file_counts(self):
        snap = build(happy_answers())
        lab = next(c for c in snap["courses"] if c["code"] == "CPEN305")
        self.assertEqual((lab["status"], lab["files"]), ("posted", 3))
        self.assertIn("3 files posted", lab["covered"])
        self.assertEqual(lab["moodle_url"], "https://uobmoodle.balamand.edu.lb/moodle/course/view.php?id=103")
        plc = next(c for c in snap["courses"] if c["code"] == "CPEN324")
        self.assertEqual(plc["status"], "empty")

    def test_courses_with_guide_keep_their_summary(self):
        snap = build(happy_answers())
        telecom = next(c for c in snap["courses"] if c["code"] == "ELEN341")
        self.assertEqual((telecom["status"], telecom["files"]), ("guide", 1))
        self.assertIn("Fourier", telecom["covered"])

    def test_deadlines_in_local_time_and_exam_placeholders(self):
        deadlines = build(happy_answers())["moodle"]["deadlines"]
        expected_due = datetime.fromtimestamp(NOW + 5 * DAY).strftime("%Y-%m-%dT%H:%M")
        self.assertEqual(deadlines[0], {"course": "CPEN310", "task": "Lab 3 is due", "due": expected_due})
        self.assertFalse(any(d["course"] == "ELEN341" and d["due"] is None for d in deadlines))
        self.assertTrue(any(d["course"] == "CPEN341" and "Midterm" in d["task"] and d["due"] is None for d in deadlines))
        self.assertFalse(any("Lab 1 report" in d["task"] for d in deadlines))

    def test_announcements_newest_first_from_news_forums_only(self):
        posts = build(happy_answers())["moodle"]["announcements"]
        self.assertEqual([p["title"] for p in posts], ["Lab moved to EC-107", "Welcome"])
        self.assertEqual(posts[0]["course"], "CPEN310")

    def test_no_moodle_data_keeps_syllabus_facts(self):
        snap = build({}, errors=["moodle site: Invalid token"])
        self.assertEqual([c["code"] for c in snap["courses"]], [c["code"] for c in FACTS["courses"]])
        self.assertEqual(snap["errors"], ["moodle site: Invalid token"])
        self.assertEqual(snap["moodle"]["announcements"], [])

    def test_missing_course_reported_only_when_moodle_answered(self):
        errors = []
        build(happy_answers(), errors)
        self.assertIn("moodle: CPEN314 is not in your Moodle course list", errors)


class TestAnnouncementsWithoutTimestamp(unittest.TestCase):
    def test_undated_posts_keep_moodle_order_and_show_no_date(self):
        answers = happy_answers()
        answers["discussions"] = {7: {"discussions": [{"subject": "Room change", "created": None},
                                                      {"subject": "Welcome", "created": None}]}}
        posts = build(answers)["moodle"]["announcements"]
        self.assertEqual([(p["title"], p["date"]) for p in posts], [("Room change", None), ("Welcome", None)])


class TestCollect(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        patcher = mock.patch.object(collector, "SNAPSHOT_PATH", Path(self.tmp.name) / "snapshot.json")
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_successful_pull_writes_the_snapshot(self):
        snap = collector.collect(pull=happy_answers)
        saved = json.loads(collector.SNAPSHOT_PATH.read_text(encoding="utf-8"))
        self.assertEqual(saved, snap)
        self.assertEqual(saved["moodle"]["deadlines"][0]["task"], "Lab 3 is due")

    def test_failed_pull_keeps_the_last_snapshot(self):
        collector.SNAPSHOT_PATH.write_text('{"last_updated": "yesterday"}', encoding="utf-8")

        def expired():
            raise collector.MoodleError("Your Moodle login expired.")

        with self.assertRaises(collector.MoodleError):
            collector.collect(pull=expired)
        self.assertEqual(json.loads(collector.SNAPSHOT_PATH.read_text(encoding="utf-8")),
                         {"last_updated": "yesterday"})


class TestSignedIn(unittest.TestCase):
    def test_login_and_microsoft_pages_are_not_signed_in(self):
        self.assertTrue(collector.signed_in("https://uobmoodle.balamand.edu.lb/moodle/my/"))
        self.assertFalse(collector.signed_in("https://uobmoodle.balamand.edu.lb/moodle/login/index.php"))
        self.assertFalse(collector.signed_in("https://login.microsoftonline.com/common/oauth2/authorize"))


if __name__ == "__main__":
    unittest.main()
