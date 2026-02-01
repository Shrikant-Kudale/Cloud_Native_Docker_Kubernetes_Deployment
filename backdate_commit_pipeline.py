#!/usr/bin/env python3
"""Interactive back-dated commit pipeline for Cloud-Native-Docker-Kubernetes-Deployment.

Standard library only. Run from VS Code's terminal after extracting the ZIP:

    python backdate_commit_pipeline.py

It creates commits for Day-01 (2026-02-01) through Day-28 (2026-02-28), using
randomised IST (+05:30) timestamps between 09:15:00 and 22:45:00 for each day.
"""

import json
import os
import random
import subprocess
import sys
from datetime import date, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parent
START_DATE = date(2026, 2, 1)
TOTAL_DAYS = 28
TZ_OFFSET = "+05:30"
WINDOW_START = 9 * 3600 + 15 * 60      # 09:15:00
WINDOW_END = 22 * 3600 + 45 * 60       # 22:45:00
ROOT_FILES = ["README.md", "repo_metadata.json", "backdate_commit_pipeline.py", ".gitignore"]


# --------------------------------------------------------------------------- git helpers
def git(*args, env=None, check=True):
    """Run a git command in the repo root and return the CompletedProcess."""
    result = subprocess.run(
        ["git", *args], cwd=ROOT, env=env, text=True, capture_output=True
    )
    if check and result.returncode != 0:
        cmd = "git " + " ".join(args)
        raise RuntimeError(f"`{cmd}` failed:\n{result.stderr.strip() or result.stdout.strip()}")
    return result


def has_commits():
    return git("rev-parse", "--verify", "HEAD", check=False).returncode == 0


def ensure_repo_and_branch():
    if git("--version", check=False).returncode != 0:
        sys.exit("git is not installed or not on PATH.")

    if not (ROOT / ".git").exists():
        print("[*] No .git directory found - running `git init`")
        git("init")

    current = git("symbolic-ref", "--short", "HEAD", check=False).stdout.strip()
    if current != "main":
        if has_commits():
            git("branch", "-M", "main")
        else:
            git("symbolic-ref", "HEAD", "refs/heads/main")
        print("[*] Active branch set to main")
    else:
        print("[*] Active branch is main")


def ensure_identity():
    name = git("config", "user.name", check=False).stdout.strip()
    email = git("config", "user.email", check=False).stdout.strip()
    if name and email:
        print(f"[*] Using git identity: {name} <{email}>")
        return
    print("[!] git user.name / user.email are not configured for this repo.")
    print("    Use the email linked to your GitHub account so commits are attributed to you.")
    while not name:
        name = input("Enter git user.name: ").strip()
    while not email or "@" not in email:
        email = input("Enter git user.email: ").strip()
    git("config", "user.name", name)
    git("config", "user.email", email)


# --------------------------------------------------------------------------- input helpers
def ask_int(prompt):
    while True:
        raw = input(prompt).strip()
        try:
            return int(raw)
        except ValueError:
            print("  Please enter a whole number.")


def ask_limits():
    while True:
        min_commits = ask_int("Enter minimum commits per day (e.g., 1): ")
        max_commits = ask_int("Enter maximum commits per day (e.g., 8): ")
        if 1 <= min_commits <= max_commits:
            return min_commits, max_commits
        print("  Invalid range: require 1 <= min_commits <= max_commits. Try again.\n")


# --------------------------------------------------------------------------- planning helpers
def day_files(day_no):
    """Files for a day: README first, metadata.json last, everything else sorted between."""
    folder = ROOT / f"Day-{day_no:02d}"
    rels = [
        p.relative_to(ROOT).as_posix()
        for p in folder.rglob("*")
        if p.is_file() and p.name != "CHANGELOG.md"
    ]
    rels.sort()
    readme = f"Day-{day_no:02d}/README.md"
    meta = f"Day-{day_no:02d}/metadata.json"
    middle = [r for r in rels if r not in (readme, meta)]
    ordered = ([readme] if readme in rels else []) + middle + ([meta] if meta in rels else [])
    if day_no == 1:
        ordered = [f for f in ROOT_FILES if (ROOT / f).exists()] + ordered
    return ordered


def load_messages(day_no):
    meta_path = ROOT / f"Day-{day_no:02d}" / "metadata.json"
    with open(meta_path, encoding="utf-8") as fh:
        return json.load(fh)["commit_messages"]


def pick_messages(messages, n):
    """Return n messages in their original (logical) order; add follow-ups if n > len."""
    if n <= len(messages):
        idx = sorted(random.sample(range(len(messages)), n))
        return [messages[i] for i in idx]
    extras = [f"{random.choice(messages)} (follow-up {k})" for k in range(1, n - len(messages) + 1)]
    return list(messages) + extras


def random_times(day, n):
    pool = range(WINDOW_START, WINDOW_END + 1)
    seconds = sorted(random.sample(pool, n)) if n <= len(pool) else sorted(random.choices(pool, k=n))
    stamps = []
    for s in seconds:
        h, rem = divmod(s, 3600)
        m, sec = divmod(rem, 60)
        stamps.append(f"{day.isoformat()}T{h:02d}:{m:02d}:{sec:02d}{TZ_OFFSET}")
    return stamps


def split_into_chunks(items, n):
    base, extra = divmod(len(items), n)
    chunks, pos = [], 0
    for i in range(n):
        size = base + (1 if i < extra else 0)
        chunks.append(items[pos:pos + size])
        pos += size
    return chunks


def append_changelog(day_no, stamp, message):
    path = ROOT / f"Day-{day_no:02d}" / "CHANGELOG.md"
    new_file = not path.exists()
    with open(path, "a", encoding="utf-8") as fh:
        if new_file:
            fh.write(f"# Day {day_no:02d} Changelog\n\n")
        fh.write(f"- {stamp}: {message}\n")
    return path.relative_to(ROOT).as_posix()


def staged_changes():
    return git("diff", "--cached", "--quiet", check=False).returncode == 1


def commit(message, stamp):
    env = os.environ.copy()
    env["GIT_AUTHOR_DATE"] = stamp
    env["GIT_COMMITTER_DATE"] = stamp
    git("-c", "commit.gpgsign=false", "commit", "--no-verify", "-m", message, env=env)


# --------------------------------------------------------------------------- main
def main():
    print("=" * 72)
    print(" Cloud-Native-Docker-Kubernetes-Deployment : back-dated commit pipeline")
    print("=" * 72)

    ensure_repo_and_branch()
    ensure_identity()

    if has_commits():
        answer = input("This repository already has commits. Continue and add more? (y/N): ").strip().lower()
        if answer != "y":
            sys.exit("Aborted.")

    min_commits, max_commits = ask_limits()
    summary = []

    for day_no in range(1, TOTAL_DAYS + 1):
        day = START_DATE + timedelta(days=day_no - 1)
        n = random.randint(min_commits, max_commits)
        files = day_files(day_no)
        messages = pick_messages(load_messages(day_no), n)
        stamps = random_times(day, n)

        if n <= len(files):
            plan = split_into_chunks(files, n)          # each commit stages a slice of the files
        else:
            plan = [[f] for f in files] + [[] for _ in range(n - len(files))]  # [] -> changelog-only commit

        created = 0
        for chunk, message, stamp in zip(plan, messages, stamps):
            for rel in chunk:
                git("add", "--", rel)
            if not chunk or not staged_changes():
                rel = append_changelog(day_no, stamp, message)   # guarantees a valid diff
                git("add", "--", rel)
            commit(message, stamp)
            created += 1

        summary.append((day_no, day.isoformat(), created, len(files)))
        print(f"  Day-{day_no:02d} {day.isoformat()}  ->  {created} commit(s)")

    # ---- summary table
    print("\n" + "-" * 52)
    print(f"{'Day':<8}{'Date':<14}{'Commits':>9}{'Files':>9}")
    print("-" * 52)
    for day_no, iso, created, nfiles in summary:
        print(f"Day-{day_no:02d}  {iso:<14}{created:>9}{nfiles:>9}")
    print("-" * 52)
    print(f"{'TOTAL':<22}{sum(r[2] for r in summary):>9}{sum(r[3] for r in summary):>9}")

    print("\nDone. Next steps:")
    print("  1) git remote add origin https://github.com/<your-username>/Cloud-Native-Docker-Kubernetes-Deployment.git")
    print("  2) git push -u origin main")
    print("Tip: verify dates with `git log --format='%ad | %s' --date=iso | head`.")


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit("\nInterrupted.")
    except RuntimeError as exc:
        sys.exit(f"\n[error] {exc}")
