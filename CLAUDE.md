# KTBT: Claude Code

Claude Code loads this file at the start of every session. The map, the gotchas and how to work are in START-HERE.md, pulled in below, after the one rule that comes first.

## Updates: the rule that keeps being missed

In a thread the user sees a spinner and your messages, never your commands. You can't feel time passing, so count steps, not minutes:

- **A line every 3 tool calls at most:** `[HH:MM]` from `date`, what's done, what's next. One line is plenty.
- **A line between rounds:** never two test runs, or a test run and a round of fixes, without one.
- **Waiting on a background run** (the full tests, an autoplay batch, a bench): wait in steps of about 2 minutes (`sleep 120`, then read its log), and post a line after each step with how far it's got. Never one long wait.
- **Saying something will take a while:** give the clock time it should finish.

2 Dec, PD controls Stage 1: nothing from 10:05 to 10:14, or from 10:17 to 10:27, though the work went well.

@START-HERE.md

## What's different in Claude Code

START-HERE was written for the Claude chat, which works through a Linux VM beside the PC. Here you're on the PC itself, so:

- **Skip the chat's machinery:** the scratch copy in `/tmp`, the Linux Godot, `device_bash`, `device_commit_files`, `SendUserMessage` and the time tool are the chat's. Edit the project's files directly.
- **Tests:** `python tools/run_tests.py` in the project (it finds the Windows Godot in `tools/godot_path.txt`); `--quick` while working, the full run before saying anything's done. Results in `reports/`; Godot's log in `%APPDATA%\Godot\app_userdata\KTBT\logs\godot.log`. Nothing with a window.
- **Progress:** in the main conversation the user sees each command as it runs, so one plain-English line before each step is enough. In a thread (or anywhere the commands aren't shown), Updates at the top of this file.
- **Timestamps:** start each reply with `[HH:MM]` UK time copied from `date +%H:%M`, run just before writing it (never worked out or carried forward). Once a hook or the status line shows the time, this rule goes.
- **Commit and push (sync) only when the user says to,** or after asking and getting a yes: never on your own. Commits go on `main` and are pushed to `origin/main` (sync), then check `main` is level with `origin/main`. Nothing else on GitHub that changes anything (no branches, pull requests, issues or comments) without the user asking. Reading GitHub (the tests' runs, issues) is fine. (Before 2 Dec the user committed every change from VS Code; they still can.)
- **Git: only ever add to the history, never change what's there.** Every past commit stays exactly as it is, so the user can always go back.
  - **Allowed:** looking (`git status`, `log`, `diff`, `show`, `fetch`); `git add` and `git commit` (a new commit on top, only the files of this change); `git push origin main`, plain; `git pull --ff-only` (only takes GitHub's new commits when nothing here clashes).
  - **Never:** `--force` or `-f` on anything (push included, and `--force-with-lease`); `commit --amend`; `rebase`; `reset` of any kind; `revert`, `cherry-pick` or `merge` unless the user asks for that one; deleting or moving a branch or tag (here or on GitHub); `checkout`, `restore`, `clean` or `stash` that throw away changes not yet committed; rewriting history (`filter-branch`, `filter-repo`); `gc`/`prune`; changing git's settings or the remote.
  - **When git says no** (a push refused because GitHub has commits this PC doesn't, a pull that isn't a fast-forward, a clash): stop, say what it said, and ask. Never try something stronger to get round it.
- **Commits:** before committing (or suggesting a commit message), check the docs are up to date (DEVLOG, PLAN, TESTS, README, ARCHITECTURE); no session links, usernames or machine names in anything committed.
- **Long runs:** anything that may take over about 2 minutes (a bench, autoplay nights, the full tests) runs in the background, with updates as Updates at the top says (waiting in 2-minute steps, a line after each).
- **When a job stops for the user's choices:** write each question into PLAN with your recommendation and a one-line reason, and put the same in your message. Questions with no recommendation leave the user to work it out.
- **Code only, from 2 Dec 2026:** the user's trying Claude Code for all of KTBT: planning, mockups, art and checking as well as building (PLAN's Ways of working says what's still to see). The chat's KTBT project isn't used now, though START-HERE still has its notes. Nothing carries over between sessions but this repo: a new standing rule goes here or in START-HERE, not just in the conversation.
- **A new session for each new thing,** but only when it saves tokens over carrying on in this one.
