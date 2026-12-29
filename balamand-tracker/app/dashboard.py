"""Balamand Tracker dashboard: shows the snapshot collector.py pulls from Moodle.

Run from this folder:  python dashboard.py
"""
import json
import tkinter as tk
from pathlib import Path
from tkinter import ttk

import collector
import data_client

SAMPLE_PATH = Path(__file__).with_name("sample_snapshot.json")


def load_snapshot():
    """The last Moodle pull if there is one, otherwise the bundled sample."""
    snapshot = data_client.read_json(collector.SNAPSHOT_PATH)
    if snapshot is not None:
        return snapshot, "live"
    return json.loads(SAMPLE_PATH.read_text(encoding="utf-8")), "sample"


class Dashboard(tk.Tk):
    def __init__(self):
        super().__init__()
        self.title("Balamand Tracker")
        self.geometry("720x520")

        top = ttk.Frame(self)
        top.pack(fill="x", padx=10, pady=8)
        self.status = ttk.Label(top, text="Loading…", wraplength=560)
        self.status.pack(side="left")
        ttk.Button(top, text="Refresh", command=self.pull_from_moodle).pack(side="right")

        self.tabs = ttk.Notebook(self)
        self.tabs.pack(fill="both", expand=True, padx=10, pady=(0, 10))
        self.courses_tab = self._add_tab("Courses")
        self.grades_tab = self._add_tab("Grades")
        self.news_tab = self._add_tab("News")
        self.moodle_tab = self._add_tab("Moodle")

        self.show(*load_snapshot())

    def _add_tab(self, title):
        frame = ttk.Frame(self.tabs)
        self.tabs.add(frame, text=title)
        return frame

    def _clear(self, frame):
        for child in frame.winfo_children():
            child.destroy()

    def pull_from_moodle(self):
        self.status.config(text="Pulling from Moodle…")
        # Draw that message now; the pull below keeps the window busy for a few seconds.
        self.update_idletasks()
        try:
            snapshot = collector.collect()
        except (collector.MoodleError, ImportError, OSError) as exc:
            self.status.config(text=f"Couldn't pull from Moodle: {exc}")
            return
        self.show(snapshot, "live")

    def show(self, snapshot, source):
        note = "" if source == "live" else "  (sample data: run collector.py --login, then Refresh)"
        errors = snapshot.get("errors") or []
        problem = f"  |  Problem: {errors[0]}" if errors else ""
        self.status.config(text=f"Last updated: {snapshot.get('last_updated') or '?'}{note}{problem}")
        self._render_courses(snapshot)
        self._render_grades(snapshot)
        self._render_news(snapshot)
        self._render_moodle(snapshot)

    def _render_courses(self, snapshot):
        self._clear(self.courses_tab)
        for c in snapshot.get("courses", []):
            ttk.Label(self.courses_tab, text=f"{c['code']}   {c['title']}",
                      font=("Segoe UI", 10, "bold")).pack(anchor="w", pady=(6, 0))
            details = [c.get("instructor"), c.get("schedule"), c.get("room")]
            ttk.Label(self.courses_tab, text="   ".join(d for d in details if d) or c["covered"],
                      wraplength=660).pack(anchor="w")

    def _render_grades(self, snapshot):
        self._clear(self.grades_tab)
        ttk.Label(self.grades_tab, text=f"GPA: {snapshot.get('gpa') or 'not published yet'}",
                  font=("Segoe UI", 12, "bold")).pack(anchor="w", pady=6)
        for g in snapshot.get("grades", []):
            line = f"{g['course']}   {g['title']}   —   {g['grade']}   ({g['credits']} cr)"
            ttk.Label(self.grades_tab, text=line).pack(anchor="w")

    def _render_news(self, snapshot):
        self._clear(self.news_tab)
        for item in snapshot.get("news", []):
            ttk.Label(self.news_tab, text=f"[{item['date']}]  {item['title']}",
                      font=("Segoe UI", 10, "bold")).pack(anchor="w", pady=(6, 0))
            ttk.Label(self.news_tab, text=item.get("summary", ""),
                      wraplength=660).pack(anchor="w")

    def _render_moodle(self, snapshot):
        self._clear(self.moodle_tab)
        moodle = snapshot.get("moodle", {})
        ttk.Label(self.moodle_tab, text="Upcoming deadlines",
                  font=("Segoe UI", 11, "bold")).pack(anchor="w", pady=(6, 0))
        # Soonest first; items with no date yet go to the bottom.
        deadlines = sorted(moodle.get("deadlines", []), key=lambda d: (d["due"] is None, d["due"] or ""))
        for d in deadlines:
            ttk.Label(self.moodle_tab,
                      text=f"{(d['due'] or 'date not posted').replace('T', ' ')}   —   {d['course']}: {d['task']}").pack(anchor="w")
        ttk.Label(self.moodle_tab, text="Announcements",
                  font=("Segoe UI", 11, "bold")).pack(anchor="w", pady=(10, 0))
        for a in moodle.get("announcements", []):
            ttk.Label(self.moodle_tab,
                      text=f"[{a['date']}]  {a['course']}: {a['title']}").pack(anchor="w")


if __name__ == "__main__":
    Dashboard().mainloop()
