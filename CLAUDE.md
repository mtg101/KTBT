# KTBT: Claude Code

Claude Code loads this file at the start of every session. The map, the gotchas and how to work are in START-HERE.md, pulled in below; working on the PC (tests, git, commits) is at the end.

@START-HERE.md

## On the PC

Claude Code works on the PC itself, on the project's own files: it does all of KTBT (planning, mockups, art and checking as well as building: tried on 2 Dec, kept from 3 Dec). Nothing carries over between sessions but this repo: a new standing rule goes here or in START-HERE, not just in the conversation.

- **Tests:** `python tools/run_tests.py` in the project (it finds the Windows Godot in `tools/godot_path.txt`); `--quick` while working, the full run before saying anything's done; test files can be passed to run just those. Results in `reports/`; Godot's log in `%APPDATA%\Godot\app_userdata\KTBT\logs\godot.log`. Nothing with a window.
- **Progress:** the user sees each command as it runs in VS Code, so one plain-English line before each step is enough.
- **Commit and push (sync) only when the user says to,** or after asking and getting a yes: never on your own. Commits go on `main` and are pushed to `origin/main` (sync), then check `main` is level with `origin/main`. Nothing else on GitHub that changes anything (no branches, pull requests, issues or comments) without the user asking. Reading GitHub (the tests' runs, issues) is fine. (The user can still commit from VS Code.)
- **Git: only ever add to the history, never change what's there.** Every past commit stays exactly as it is, so the user can always go back.
  - **Allowed:** looking (`git status`, `log`, `diff`, `show`, `fetch`); `git add` and `git commit` (a new commit on top, only the files of this change); `git push origin main`, plain; `git pull --ff-only` (only takes GitHub's new commits when nothing here clashes).
  - **Never:** `--force` or `-f` on anything (push included, and `--force-with-lease`); `commit --amend`; `rebase`; `reset` of any kind; `revert`, `cherry-pick` or `merge` unless the user asks for that one; deleting or moving a branch or tag (here or on GitHub); `checkout`, `restore`, `clean` or `stash` that throw away changes not yet committed; rewriting history (`filter-branch`, `filter-repo`); `gc`/`prune`; changing git's settings or the remote.
  - **When git says no** (a push refused because GitHub has commits this PC doesn't, a pull that isn't a fast-forward, a clash): stop, say what it said, and ask. Never try something stronger to get round it.
- **Commits:** before committing (or suggesting a commit message), check the docs are up to date (DEVLOG, PLAN, TESTS, README, ABOUT, ARCHITECTURE); no session links, usernames or machine names in anything committed; the AI co-author line is fine.
- **The game with a window** (an autoplay batch, a bench): never over the user's screen (they may be watching a film). Start it through `python tools/launch_quietly.py [--limit MIN] -- --path . <Godot's options> -- --minimized ...`: Windows shows it minimized and unfocused from the start (the game's own `--minimized` alone comes too late: the window's already up, and can take the focus), and the launcher hands back the focus Godot grabs as it opens, saying on one line whether it stayed out of the way. A run that needs the picture (Godot draws nothing minimized: stills, snapshots, recorder frames, light) uses `--behind` (on a screen at full size but not brought forward, the focus handed back: the stills come from the game's own render, so the user's window over it doesn't matter) or `--in-front`: ask first, saying why, and run it only on a yes or while the user's away (overnight). The tests are headless already.
- **Long runs:** anything that may take over about 2 minutes (a bench, autoplay nights, the full tests) runs in the background.
- **When a job stops for the user's choices:** write each question into PLAN with your recommendation and a one-line reason, and put the same in your message. Questions with no recommendation leave the user to work it out.
- **A new session for each new thing,** but only when it saves tokens over carrying on in this one.
