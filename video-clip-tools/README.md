# Video clip tools

Python scripts that turn a section of a long video into a short vertical clip.

| Script | Job |
|---|---|
| `to_chunks.py` | Turns a caption file into timed text, to find the good moments |
| `make_clip.py` | Cuts, stacks, subtitles and compresses with FFmpeg |
| `build_clip.py` | Runs `make_clip.py` from a simple cut list |
| `channel_stats.py` | Records public view counts to a CSV file and ranks them |

Needs Python 3, FFmpeg and `yt-dlp`. Set your own channel address in `channel_stats.py`.
