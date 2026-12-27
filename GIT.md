# PowerShell prompt

What is left to do in `profile.ps1` in the `pwsh` repo.

- [ ] Path: show the full path, and only the last folder when it is over 32 characters, as in the Claude Code status line. Now it is always the last folder.
- [ ] In `_git`, replace `$branch -match '(detached)'` with `$branch -eq '(detached)'`. The parentheses are a regex group, so any branch with "detached" in its name shows as a tag or hash.
- [ ] Check on Windows, as these changes were made without running them:
  - the new icons for the counts and the slash in `rebase 1󰿟3`
  - the duration and exit code still line up on the right when there are icons in the prompt
  - a changed file named `menu file.txt` doesn't count as a conflict
