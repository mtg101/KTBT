# KTBT: Claude Code

Claude Code loads this file at the start of every session. The map, the gotchas and how to work are in START-HERE.md, pulled in here:

@START-HERE.md

## What's different in Claude Code

START-HERE was written for the Claude chat, which works through a Linux VM beside the PC. Here you're on the PC itself, so:

- **Skip the chat's machinery:** the scratch copy in `/tmp`, the Linux Godot, `device_bash`, `device_commit_files`, `SendUserMessage` and the time tool are the chat's. Edit the project's files directly.
- **Tests:** `python tools/run_tests.py` in the project (it finds the Windows Godot in `tools/godot_path.txt`); `--quick` while working, the full run before saying anything's done. Results in `reports/`; Godot's log in `%APPDATA%\Godot\app_userdata\KTBT\logs\godot.log`. Nothing with a window.
- **Progress:** in the main conversation the user sees each command as it runs, so one plain-English line before each step is enough. In a thread (or anywhere the commands aren't shown, where the user sees only a spinner), post a one-line update every couple of minutes, with what's done and what's next, for all the work, not just long runs.
- **Timestamps:** start each reply with `[HH:MM]` UK time copied from `date +%H:%M`, run just before writing it (never worked out or carried forward). Once a hook or the status line shows the time, this rule goes.
- **Never commit or push, and nothing on GitHub that changes anything** (no branches, pull requests, issues or comments), even with GitHub access: the user commits from VS Code. Reading GitHub (the tests' runs, issues) is fine.
- **Commits:** before suggesting a commit message, check the docs are up to date (DEVLOG, PLAN, TESTS, README, ARCHITECTURE); no session links, usernames or machine names in anything committed.
- **Long runs:** anything that may take over about 2 minutes (a bench, autoplay nights, the full tests) runs in the background. Say the clock time it should finish, then a one-line update every couple of minutes with what's done so far (e.g. from its log), so the user's never left with nothing for long.
- **When a job stops for the user's choices:** write each question into PLAN with your recommendation and a one-line reason, and put the same in your message. Questions with no recommendation leave the user to work it out.
- **The chat works on this repo too,** never at the same time as you: what one learns, the other only knows if it's in these docs. A new standing rule goes here or in START-HERE, not just in the conversation.
