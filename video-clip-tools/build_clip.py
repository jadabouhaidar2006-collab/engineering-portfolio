"""Build a finished clip from its cut list, so every clip is made the same way.

    python build_clip.py <clip_folder> <segment.mp4> <name>

The clip folder needs words.txt (corrected by hand), layout.txt and cuts.txt:
    title=Streamer thought he beat his opponent
    end=W STREAMER                  (optional, only for wholesome clips)
    18.2 22.6                     (start and end of each piece, in seconds inside the segment)
    37.3 43.8 | 1 hour later      (a piece can have its own title bar)
    50.0 52.0 | | full            (and its own layout, here from layout_full.txt)

Writes <name>.mp4, <name>_UPLOAD.mp4 (under 9.5 MB) and check.jpg (frames to look at).
"""
import os
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

MAKE_CLIP = os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_clip.py")


def run_make_clip(*arguments):
    subprocess.run([sys.executable, MAKE_CLIP, *map(str, arguments)], check=True)


def read_cuts(path):
    """Return (title, end_text, pieces); each piece is (start, end, title, layout_file)."""
    title, end_text, pieces = "", "", []
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line.startswith("title="):
                title = line[6:]
            elif line.startswith("end="):
                end_text = line[4:]
            elif line:
                times, own_title, layout = [part.strip() for part in (line + "||").split("|")[:3]]
                start, end = map(float, times.split())
                layout_file = f"layout_{layout}.txt" if layout else "layout.txt"
                pieces.append((start, end, own_title or title, layout_file))
    return title, end_text, pieces


def render_piece(clip_folder, segment, work, index, piece, end_text):
    # Every piece writes its own subs.ass, so pieces rendered at the same time need separate folders
    folder = os.path.join(work, str(index))
    os.makedirs(folder)
    start, end, title, layout_file = piece
    shutil.copy(os.path.join(clip_folder, "words.txt"), folder)
    shutil.copy(os.path.join(clip_folder, layout_file), os.path.join(folder, "layout.txt"))
    output = os.path.join(work, f"{index}.mp4")
    run_make_clip("render", segment, folder, start, end, output, title, end_text)
    return output


def main():
    clip_folder, segment, name = sys.argv[1:4]
    _, end_text, pieces = read_cuts(os.path.join(clip_folder, "cuts.txt"))
    output = os.path.join(clip_folder, f"{name}.mp4")
    with tempfile.TemporaryDirectory() as work:
        with ThreadPoolExecutor(3) as pool:
            jobs = [
                # the big closing text belongs on the last piece only
                pool.submit(render_piece, clip_folder, segment, work, i, piece,
                            end_text if i == len(pieces) - 1 else "")
                for i, piece in enumerate(pieces)
            ]
            rendered = [job.result() for job in jobs]
        run_make_clip("join", output, *rendered)
    run_make_clip("shrink", output, os.path.join(clip_folder, f"{name}_UPLOAD.mp4"), 9.5)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", output, "-vf", "fps=1/2,scale=216:-1,tile=9x3",
                    "-frames:v", "1", os.path.join(clip_folder, "check.jpg")], check=True)
    print(f"{name}: {sum(piece[1] - piece[0] for piece in pieces):.1f} s, {len(pieces)} pieces")


main()
