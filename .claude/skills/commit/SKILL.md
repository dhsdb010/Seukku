---
name: commit
description: Commit the Seukku working tree with a sensible message. Use when the user asks to commit, "commit the working tree changes", or "commit with a sensible message".
---

# Commit the working tree

1. Look before committing:
   ```bash
   git status --short
   git diff --stat
   git log --oneline -5
   ```
   - Nothing to commit → say so and stop.
   - On `main` → make a branch first (`git switch -c <topic>`); otherwise commit on the current branch.
   - Never commit secrets or build output (`*.xcodeproj` is generated and ignored; leave it out).

2. Make sure it still builds when Swift changed (skip for docs-only changes):
   ```bash
   cd Packages/SeukkuKit && xcodebuild test -scheme SeukkuKit -destination 'platform=iOS Simulator,name=iPhone 17' 2>&1 | grep -E "error:|✘|Test run"
   ```
   If tests fail, report it and ask before committing.

3. Stage everything the user changed in this session: `git add -A`.

4. Write the message (this repo's style, see `git log`):
   - Subject: imperative, under ~72 chars, names the user-visible change(s), joined with ";" when there are two or three
     (e.g. `Add Ruler focus face; keep Home portrait after Segment; grid set screen`).
   - Blank line, then 3–8 short "- " bullets on what changed and why. Mention test count when tests changed.
   - End with the attribution line from the current system reminder (e.g. `Co-Authored-By: Claude … <noreply@anthropic.com>`).
   - Use a heredoc: `git commit -q -F - <<'EOF' … EOF`.

5. Confirm: `git log --oneline -1 && git status --short`, then tell the user the hash and subject, and that nothing was pushed. Push only if asked.
