# The dashboard: shows backup history, runs the Ansible playbook on a timer
# and when you press the button. The JSON files in /backups are the only state.

import glob
import hashlib
import json
import os
import subprocess
import threading
import time

from flask import Flask, redirect, render_template

app = Flask(__name__)

BACKUP_DIR = os.environ.get("BACKUP_DIR", "/backups")
INTERVAL_SECONDS = int(os.environ.get("BACKUP_INTERVAL_MINUTES", "10")) * 60

# Only one backup may run at a time. Holding this lock means "a backup is running".
backup_lock = threading.Lock()


# ---------- Running backups ----------

def run_playbook():
    """Run the Ansible playbook, then free the lock."""
    try:
        # Run from inside the ansible folder so it finds ansible.cfg and inventory.ini
        subprocess.run(["ansible-playbook", "playbook.yml"], cwd="ansible")
    finally:
        backup_lock.release()


def start_backup():
    """Start a backup in the background, unless one is already running."""
    if backup_lock.acquire(blocking=False):
        threading.Thread(target=run_playbook).start()


def scheduler():
    """Run a backup every few minutes."""
    time.sleep(20)  # give the databases time to start up first
    while True:
        start_backup()
        time.sleep(INTERVAL_SECONDS)


# ---------- Reading results ----------

def file_is_intact(backup):
    """Is the dump still the same file we verified? (compares sha256 hashes)"""
    if backup["status"] != "VERIFIED":
        return None  # nothing to compare yet
    try:
        with open(os.path.join(BACKUP_DIR, backup["file"]), "rb") as f:
            return hashlib.sha256(f.read()).hexdigest() == backup["sha256"]
    except FileNotFoundError:
        return False


def load_backups():
    """Read every result file, newest first."""
    backups = []
    for path in sorted(glob.glob(os.path.join(BACKUP_DIR, "backup_*.json")), reverse=True):
        with open(path) as f:
            backup = json.load(f)
        backup["intact"] = file_is_intact(backup)
        backups.append(backup)
    return backups


def summarize(backups):
    """Turn the newest backup into the big message at the top of the page."""
    if not backups:
        return {"level": "warn", "title": "No backups yet",
                "detail": "The first backup starts shortly after startup. You can also press Run backup now."}

    latest = backups[0]
    if latest["status"] == "FAILED":
        return {"level": "bad", "title": "Your latest backup failed",
                "detail": latest["message"]}
    if latest["intact"] is False:
        return {"level": "bad", "title": "Your latest backup changed after it was verified",
                "detail": "The file no longer matches its checksum. Don't trust it."}
    if latest["status"] == "UNVERIFIED":
        return {"level": "warn", "title": "Your latest backup hasn't been tested yet",
                "detail": "The restore test is still running."}
    return {"level": "ok", "title": "Your latest backup restores correctly",
            "detail": latest["file"] + " was restored into a scratch database and the row counts matched."}


# ---------- Pages ----------

@app.route("/")
def index():
    backups = load_backups()
    counts = {status: sum(1 for b in backups if b["status"] == status)
              for status in ("VERIFIED", "UNVERIFIED", "FAILED")}
    return render_template("index.html", backups=backups, counts=counts,
                           summary=summarize(backups), running=backup_lock.locked())


@app.route("/backup", methods=["POST"])
def backup_now():
    start_backup()
    return redirect("/")


@app.route("/corrupt", methods=["POST"])
def corrupt_latest():
    # DEMO ONLY: damage the newest dump so you can watch the checksum catch it
    dumps = sorted(glob.glob(os.path.join(BACKUP_DIR, "backup_*.sql")), reverse=True)
    if dumps:
        with open(dumps[0], "a") as f:
            f.write("\n-- someone changed this file\n")
    return redirect("/")


if __name__ == "__main__":
    threading.Thread(target=scheduler, daemon=True).start()
    app.run(host="0.0.0.0", port=5000)
