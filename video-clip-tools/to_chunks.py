"""Turn a YouTube json3 caption file into timestamped text chunks.

Usage: python to_chunks.py <captions.json3> <out_dir> <minutes_per_chunk>
"""
import json
import os
import sys

LINE_SECONDS = 10  # one transcript line per ~10 s keeps timestamps precise enough to cut a clip


def stamp(seconds):
    h, rest = divmod(int(seconds), 3600)
    m, s = divmod(rest, 60)
    return f"{h}:{m:02d}:{s:02d}"


def read_words(path):
    """Return a list of (start_seconds, text) for every caption segment."""
    with open(path, encoding="utf-8") as f:
        events = json.load(f)["events"]
    words = []
    for event in events:
        base_ms = event.get("tStartMs", 0)
        for seg in event.get("segs", []):
            text = seg.get("utf8", "").replace("\n", " ")
            if text.strip():
                words.append(((base_ms + seg.get("tOffsetMs", 0)) / 1000, text))
    return words


def to_lines(words):
    """Group words into lines that each cover LINE_SECONDS of the video."""
    lines = []
    line_start, parts = None, []
    for start, text in words:
        if line_start is None:
            line_start = start
        if start - line_start >= LINE_SECONDS:
            lines.append((line_start, "".join(parts).strip()))
            line_start, parts = start, []
        parts.append(text)
    if parts:
        lines.append((line_start, "".join(parts).strip()))
    return lines


def main():
    captions, out_dir, minutes = sys.argv[1], sys.argv[2], int(sys.argv[3])
    os.makedirs(out_dir, exist_ok=True)
    lines = to_lines(read_words(captions))
    chunk_seconds = minutes * 60
    chunks = {}
    for start, text in lines:
        chunks.setdefault(int(start // chunk_seconds), []).append(f"[{stamp(start)}] {text}")
    for index, chunk_lines in sorted(chunks.items()):
        with open(os.path.join(out_dir, f"chunk_{index:02d}.txt"), "w", encoding="utf-8") as f:
            f.write("\n".join(chunk_lines))
    total_chars = sum(len(t) for _, t in lines)
    print(f"{len(lines)} lines, {len(chunks)} chunks, {total_chars} chars, ends at {stamp(lines[-1][0])}")


main()
