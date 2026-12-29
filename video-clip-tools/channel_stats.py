"""Record and rank the views of the channel's public Shorts.

    python channel_stats.py

Reads public numbers only (no login), adds one row per Short to stats.csv,
and prints a ranking. A Short is marked NEW the first time it is seen after a full day
in public: that is when its batch report is due.
"""
import csv
import os
import subprocess
import sys
import time

CHANNEL = "https://www.youtube.com/channel/YOUR_CHANNEL_ID/shorts"
STATS_FILE = "stats.csv"
COLUMNS = ["checked", "id", "hours_public", "views", "likes", "comments", "title"]
NEWEST = 20  # each Short takes a second or two to read, so older ones are left out


def fetch_shorts():
    fields = "%(id)s\t%(timestamp)s\t%(view_count)s\t%(like_count)s\t%(comment_count)s\t%(title)s"
    command = [sys.executable, "-m", "yt_dlp", "--no-warnings", "--ignore-errors", "--skip-download",
               "--playlist-end", str(NEWEST), "--encoding", "utf-8", "--print", fields, CHANNEL]
    output = subprocess.run(command, capture_output=True, text=True, encoding="utf-8").stdout
    shorts = []
    for line in output.splitlines():
        video_id, published, views, likes, comments, title = line.split("\t", 5)
        if not published.isdigit() or not views.isdigit():
            continue
        shorts.append({
            "checked": time.strftime("%Y-%m-%d %H:%M"), "id": video_id,
            "hours_public": round((time.time() - int(published)) / 3600, 1),
            "views": int(views), "title": title,
            # YouTube sends "NA" when a count is zero or hidden
            "likes": likes.replace("NA", "0"), "comments": comments.replace("NA", "0"),
        })
    return shorts


def read_history():
    if not os.path.exists(STATS_FILE):
        return []
    with open(STATS_FILE, encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def save(shorts, first_time):
    with open(STATS_FILE, "a", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, COLUMNS)
        if first_time:
            writer.writeheader()
        writer.writerows(shorts)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    shorts = fetch_shorts()
    if not shorts:
        sys.exit("Could not read the channel: nothing was recorded.")
    history = read_history()
    save(shorts, first_time=not history)

    already_reported = {row["id"] for row in history if float(row["hours_public"]) >= 24}
    last_views = {row["id"]: int(row["views"]) for row in history}
    due = 0
    print("views | gained since last check | hours public | likes | comments | title")
    for short in sorted(shorts, key=lambda s: s["views"], reverse=True):
        gained = short["views"] - last_views.get(short["id"], 0)
        # older than a week means it was public before this file existed, not a new batch
        is_new = 24 <= short["hours_public"] <= 168 and short["id"] not in already_reported
        due += is_new
        print(f"{short['views']} | +{gained} | {short['hours_public']} | {short['likes']} | "
              f"{short['comments']} | {short['title']}{'  [NEW]' if is_new else ''}")
    print(f"REPORT DUE: {'yes, ' + str(due) + ' new' if due else 'no'}")


main()
