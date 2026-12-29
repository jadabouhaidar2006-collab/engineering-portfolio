"""Reads and writes snapshot JSON files for the collector and the dashboard."""
import json
import os
from pathlib import Path


def read_json(path):
    """Return the snapshot dict stored at path, or None if there is no readable file."""
    path = Path(path)
    if not path.exists():
        return None
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (json.JSONDecodeError, OSError):
        # A corrupt or unreadable file is treated as "no snapshot" rather than crashing.
        return None


def write_json(path, snapshot):
    """Save a snapshot dict as JSON."""
    path = Path(path)
    temp = path.with_suffix(".tmp")
    temp.write_text(json.dumps(snapshot, indent=2, ensure_ascii=False), encoding="utf-8")
    # Swap the finished file in at once, so a viewer never reads a half-written snapshot.
    os.replace(temp, path)
