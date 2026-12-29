"""Opens the Balamand Tracker web view and pulls fresh data from Moodle.

The "Balamand Tracker" shortcut in this folder runs this with pythonw,
so there's no console window. Problems are shown in small message boxes instead.
"""
import socket
import sys
import threading
import time
import webbrowser
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from tkinter import Tk, messagebox

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE / "app"))
import collector  # noqa: E402  (needs the sys.path line above)

PORT = 8765
URL = f"http://127.0.0.1:{PORT}/balamand-tracker/web/"
# The page re-checks for new data every minute; ten quiet minutes means its tab was closed.
IDLE_LIMIT = 10 * 60
last_request = time.time()


class QuietHandler(SimpleHTTPRequestHandler):
    # Runs once per request. The default version prints to the console, which pythonw
    # doesn't have (it would crash), so this records the request time instead.
    def log_message(self, *args):
        global last_request
        last_request = time.time()


def already_running():
    with socket.socket() as s:
        return s.connect_ex(("127.0.0.1", PORT)) == 0


def ask(title, question):
    root = Tk()
    root.withdraw()
    answer = messagebox.askyesno(title, question)
    root.destroy()
    return answer


def warn(title, message):
    root = Tk()
    root.withdraw()
    messagebox.showwarning(title, message)
    root.destroy()


def pull():
    try:
        collector.collect()
    except ImportError:
        warn("Balamand Tracker", "Playwright isn't installed, so Moodle can't be pulled.\n\n"
             "Run:  python -m pip install playwright")
    except collector.MoodleError as exc:
        if "login expired" not in str(exc):
            warn("Balamand Tracker", f"Couldn't pull from Moodle:\n{exc}\n\nShowing your last data.")
            return
        if ask("Balamand Tracker", "You're not signed in to Moodle.\n\n"
               "Open a window to sign in with Imail now?"):
            try:
                collector.login()
                collector.collect()
            except collector.MoodleError as retry_exc:
                warn("Balamand Tracker", f"Couldn't pull from Moodle:\n{retry_exc}")


def main():
    if already_running():
        # A tracker server is already up from an earlier launch: just show the page.
        webbrowser.open(URL)
        return

    # Serve the whole repo so the page can also open the study guides in Fall Sem 26-27/.
    handler = partial(QuietHandler, directory=str(HERE.parent))
    server = ThreadingHTTPServer(("127.0.0.1", PORT), handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    webbrowser.open(URL)

    pull()

    while time.time() - last_request < IDLE_LIMIT:
        time.sleep(30)
    server.shutdown()


if __name__ == "__main__":
    main()
