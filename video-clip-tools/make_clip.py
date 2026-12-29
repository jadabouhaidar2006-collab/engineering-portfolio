"""Cut a vertical Short with word-by-word subtitles out of a stream segment.

Step 1:  python make_clip.py words  <captions.json3> <segment_start_s> <segment_length_s> <clip_folder>
         writes words.txt (one caption word per line) so the text can be corrected by hand
Step 2:  python make_clip.py render <segment.mp4> <clip_folder> <start_s> <end_s> <output.mp4> [title] [end_text]
         start/end are seconds inside the segment; writes subs.ass and the final video
         end_text is big text shown over the last seconds, e.g. "W STREAMER"
Step 3:  python make_clip.py join <output.mp4> <piece1.mp4> <piece2.mp4> ...
         only for a clip built from several pieces
Step 4:  python make_clip.py music <clip.mp4> <music.mp3> <start_s> <volume> <output.mp4>
         optional; volume is a fraction of the song's own loudness, e.g. 0.12
Step 5:  python make_clip.py shrink <clip.mp4> <output.mp4> <max_megabytes>
         optional; makes a smaller copy for uploads that have a file-size limit

A streamer whose facecam sits somewhere else needs a layout.txt in the clip folder:
    cam=612:460:0:595
    game=1050:1080:620:0
Each value is an ffmpeg crop, written width:height:x:y in the 1920x1080 source.
Two optional lines give the game more room:
    top=440      (height of the facecam panel; the game gets the rest of the 1920)
    subs=1480    (height of the subtitles; without it they sit where the two panels meet)
"""
import json
import os
import subprocess
import sys

# Default layout (Streamer's 1920x1080 stream): facecam bottom-left, game everywhere else.
# The game crop starts at x=620 so the facecam is not shown twice.
DEFAULT_LAYOUT = {"cam": "612:460:0:595", "game": "1050:1080:620:0"}
CAM_HEIGHT = 810  # default facecam panel height in the 1080x1920 output; subtitles sit on this seam

MAX_WORDS = 3
MAX_CHARS = 18  # more than this does not fit the 1080 px width at this font size
END_TEXT_SECONDS = 2.5  # how long the big closing text (e.g. "W STREAMER") stays up at the end
HIGHLIGHT = "&H00DDFF&"  # yellow; ASS colours are written blue-green-red, not red-green-blue

ASS_HEADER = f"""[Script Info]
ScriptType: v4.00+
PlayResX: 1080
PlayResY: 1920

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: J,Arial Black,72,&H00FFFFFF,&H00FFFFFF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,7,0,5,40,40,0,1
Style: A,Arial Black,72,&H00FFDC78,&H00FFDC78,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,7,0,5,40,40,0,1
Style: T,Arial Black,50,&H00FFFFFF,&H00FFFFFF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,3,10,0,8,40,40,0,1
Style: E,Arial Black,140,&H00FFFFFF,&H00FFFFFF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,10,0,5,40,40,0,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
"""


def dump_words(captions_path, segment_start, segment_length, clip_folder):
    """Write the caption words of one segment to words.txt, with times relative to the segment."""
    with open(captions_path, encoding="utf-8") as f:
        events = json.load(f)["events"]
    speaker = "J"
    lines = [">> J"]
    for event in events:
        for seg in event.get("segs", []):
            time = (event.get("tStartMs", 0) + seg.get("tOffsetMs", 0)) / 1000 - segment_start
            word = seg.get("utf8", "").strip()
            if not word or not 0 <= time <= segment_length:
                continue
            if word.startswith(">>"):
                # YouTube marks a speaker change with ">>" but is often wrong, so these lines get checked by hand
                speaker = "A" if speaker == "J" else "J"
                lines.append(f">> {speaker}")
                word = word[2:].strip()
            lines.append(f"{time:.2f} {word}")
    os.makedirs(clip_folder, exist_ok=True)
    with open(os.path.join(clip_folder, "words.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


def read_words(clip_folder, start, end):
    """Return (time, speaker, word) for every word between start and end, with time counted from start."""
    words = []
    speaker = "J"
    with open(os.path.join(clip_folder, "words.txt"), encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line.startswith(">>"):
                speaker = line[2:].strip()
            elif line:
                time, word = line.split(" ", 1)
                if start <= float(time) <= end:
                    words.append((float(time) - start, speaker, word))
    return words


def group_words(words):
    """Split the words into short on-screen groups of 1 to 3 words."""
    groups = []
    for word in words:
        time, speaker, text = word
        last = groups[-1] if groups else None
        starts_new_group = (
            last is None
            or last[-1][1] != speaker
            or len(last) == MAX_WORDS
            or len(" ".join(w[2] for w in last)) + 1 + len(text) > MAX_CHARS
            or time - last[-1][0] > 0.7
            or last[-1][2][-1] in ".?!"
        )
        if starts_new_group:
            groups.append([word])
        else:
            last.append(word)
    return groups


def ass_time(seconds):
    hundredths = round(seconds * 100)
    return f"{hundredths // 360000}:{hundredths // 6000 % 60:02d}:{hundredths // 100 % 60:02d}.{hundredths % 100:02d}"


def write_subtitles(groups, clip_folder, title, length, end_text, height):
    """Write subs.ass: each group stays on screen while the word being spoken turns yellow."""
    lines = []
    if title:
        lines.append(f"Dialogue: 1,{ass_time(0)},{ass_time(length)},T,,0,0,0,,{{\\pos(540,60)}}{title}")
    if end_text:
        # \fad(300,0) fades the text in over 0.3 s so it does not just pop onto the screen
        start = ass_time(length - END_TEXT_SECONDS)
        lines.append(f"Dialogue: 2,{start},{ass_time(length)},E,,0,0,0,,{{\\pos(540,330)\\fad(300,0)}}{end_text}")
    for index, group in enumerate(groups):
        last_word_time = group[-1][0]
        group_end = last_word_time + 0.9
        if index + 1 < len(groups):
            group_end = min(group_end, groups[index + 1][0][0])
        shown = [w[2].strip(",.").upper() for w in group]
        for i, (time, speaker, _) in enumerate(group):
            word_end = group[i + 1][0] if i + 1 < len(group) else group_end
            parts = list(shown)
            parts[i] = f"{{\\c{HIGHLIGHT}}}{parts[i]}{{\\r}}"  # \r resets to the speaker's normal colour
            text = f"{{\\pos(540,{height})}}" + " ".join(parts)
            lines.append(f"Dialogue: 0,{ass_time(time)},{ass_time(word_end)},{speaker},,0,0,0,,{text}")
    with open(os.path.join(clip_folder, "subs.ass"), "w", encoding="utf-8") as f:
        f.write(ASS_HEADER + "\n".join(lines) + "\n")


def read_layout(clip_folder):
    """Return the cam and game crops: layout.txt in the clip folder if present, else the default."""
    layout = dict(DEFAULT_LAYOUT)
    path = os.path.join(clip_folder, "layout.txt")
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            for line in f:
                if "=" in line:
                    key, value = line.strip().split("=", 1)
                    layout[key] = value
    return layout


def render(segment_path, clip_folder, start, end, output_path):
    """Stack facecam over game in 1080x1920 and burn the subtitles in."""
    layout = read_layout(clip_folder)
    cam_height = int(layout.get("top", CAM_HEIGHT))
    game_height = 1920 - cam_height
    filters = (
        f"[0:v]split[a][b];"
        f"[a]crop={layout['cam']},scale=1080:{cam_height}[cam];"
        f"[b]crop={layout['game']},scale=1080:{game_height}[game];"
        f"[cam][game]vstack,ass=subs.ass[v]"
    )
    command = [
        "ffmpeg", "-y", "-v", "error",
        "-ss", str(start), "-t", str(end - start), "-i", os.path.abspath(segment_path),
        "-filter_complex", filters, "-map", "[v]", "-map", "0:a",
        "-c:v", "libx264", "-crf", "20", "-preset", "medium", "-c:a", "aac", "-b:a", "160k",
        os.path.abspath(output_path),
    ]
    # Run inside the clip folder so the filter can say "subs.ass": a full Windows path
    # (C:\...) breaks ffmpeg's filter syntax because of the colon and backslashes.
    subprocess.run(command, cwd=clip_folder, check=True)


def join(output_path, pieces):
    """Glue finished pieces into one video, one after the other."""
    command = ["ffmpeg", "-y", "-v", "error"]
    for piece in pieces:
        command += ["-i", piece]
    # concat needs every piece's video and audio listed in play order: [0:v][0:a][1:v][1:a]...
    inputs = "".join(f"[{i}:v][{i}:a]" for i in range(len(pieces)))
    command += [
        "-filter_complex", f"{inputs}concat=n={len(pieces)}:v=1:a=1[v][a]", "-map", "[v]", "-map", "[a]",
        "-c:v", "libx264", "-crf", "20", "-preset", "medium", "-c:a", "aac", "-b:a", "160k",
        output_path,
    ]
    subprocess.run(command, check=True)


def clip_length(clip_path):
    """Return the length of a video in seconds."""
    probe = ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", clip_path]
    return float(subprocess.run(probe, capture_output=True, text=True, check=True).stdout)


def shrink(clip_path, output_path, max_megabytes):
    """Write a smaller copy of the clip that stays under max_megabytes."""
    audio_kbps = 96
    # size = bitrate x time, so the bitrate that fits is size / time; keep 8% spare for container overhead
    total_kbps = max_megabytes * 8000 / clip_length(clip_path)
    video_kbps = int(total_kbps * 0.92) - audio_kbps
    # below about 1500 kbps a 1080p picture turns blocky, so a smaller picture looks better
    scale = [] if video_kbps >= 1500 else ["-vf", "scale=720:1280"]
    command = [
        "ffmpeg", "-y", "-v", "error", "-i", clip_path, "-r", "30", *scale,
        # H.265 keeps more detail than H.264 at the same size; hvc1 is the tag players expect for it
        "-c:v", "libx265", "-preset", "medium", "-b:v", f"{video_kbps}k", "-tag:v", "hvc1",
        "-x265-params", "log-level=error", "-c:a", "aac", "-b:a", f"{audio_kbps}k",
        output_path,
    ]
    subprocess.run(command, check=True)


def add_music(clip_path, music_path, start, volume, output_path):
    """Lay a quiet music track under the clip's own sound, starting at `start` seconds."""
    length = clip_length(clip_path)
    music_length = length - start
    filters = (
        f"[1:a]volume={volume},afade=t=in:d=1,afade=t=out:st={music_length - 2}:d=2,"
        f"adelay={int(start * 1000)}:all=1[music];"
        # normalize=0 stops amix from halving the voice volume when it adds the second track
        f"[0:a][music]amix=inputs=2:duration=first:normalize=0[a]"
    )
    command = [
        "ffmpeg", "-y", "-v", "error", "-i", clip_path,
        "-stream_loop", "-1", "-i", music_path,  # loop the song in case it is shorter than the clip
        "-filter_complex", filters, "-map", "0:v", "-map", "[a]",
        "-c:v", "copy", "-c:a", "aac", "-b:a", "160k", "-t", str(length),
        output_path,
    ]
    subprocess.run(command, check=True)


def main():
    if sys.argv[1] == "words":
        dump_words(sys.argv[2], float(sys.argv[3]), float(sys.argv[4]), sys.argv[5])
    elif sys.argv[1] == "render":
        segment, clip_folder, output = sys.argv[2], sys.argv[3], sys.argv[6]
        start, end = float(sys.argv[4]), float(sys.argv[5])
        title = sys.argv[7] if len(sys.argv) > 7 else ""
        groups = group_words(read_words(clip_folder, start, end))
        end_text = sys.argv[8] if len(sys.argv) > 8 else ""
        layout = read_layout(clip_folder)
        height = int(layout.get("subs", layout.get("top", CAM_HEIGHT)))
        write_subtitles(groups, clip_folder, title, end - start, end_text, height)
        render(segment, clip_folder, start, end, output)
    elif sys.argv[1] == "join":
        join(sys.argv[2], sys.argv[3:])
    elif sys.argv[1] == "shrink":
        shrink(sys.argv[2], sys.argv[3], float(sys.argv[4]))
    elif sys.argv[1] == "music":
        add_music(sys.argv[2], sys.argv[3], float(sys.argv[4]), float(sys.argv[5]), sys.argv[6])


main()
