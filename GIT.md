# Git prompt

Ideas for the git part of the zsh (Powerlevel10k) and PowerShell prompts. Nothing here is implemented in this repo yet.

- PowerShell already shows git state as yellow words. It still uses the old symbols.
- p10k shows no git state and uses the same old symbols.

## Icons

All icons are in Cascadia Code NF 2407.024, checked on Windows. *Suggested* and *Alternatives* are Material Design icons. *Octicons* is a second matching set.

### Counts

| Meaning | Now | Suggested | Alternatives | Octicons |
| --- | --- | --- | --- | --- |
| behind | `↓2` | `󰁅2` | `󱦳` `󰜮` `󰅀` | `` |
| ahead | `↑2` | `󰁝2` | `󱦲` `󰜷` `󰅃` | `` |
| stash | `←1` | `󰀼1` | `󱈎` `󰚇` `󰌨` | `` |
| conflict | `?1` | `󰀦1` | `󰀪` `󰗖` `󰅜` | `` |
| staged | `+3` | `󰐕3` | `󰐖` `󰜄` `󰄬` | `` |
| unstaged | `~2` | `󰏫2` | `󰲶` `󰏭` `󰜥` | `` |
| untracked | `*1` | `󰝒1` | `󰻭` `󰋖` `󰛄` | `` |

p10k also shows push remote counts as `⇣` and `⇡`. No replacement picked yet.

### Branch and similar

| Meaning | Now | Suggested | Alternatives | Octicons |
| --- | --- | --- | --- | --- |
| branch | `master` | `󰘬 master` | | `` |
| hash | `635fa06` | `󰜘 635fa06` | | `` |
| tag | `v1.2` | `󰓹 v1.2` | `󰓼` | `` |
| worktree | `tree` | `󰙅 tree` | `󱏒` `󰐅` `󰉕` | `` |

### State

| Meaning | Word | Icon | Alternatives | Octicons |
| --- | --- | --- | --- | --- |
| merge | `merge` | `󰘭` | `󰃸` `󰽜` | `` |
| rebase | `rebase 2/5` | `󱓍 2/5` | `󱓎` `󰓢` | `` |
| cherry-pick | `cherry-pick` | `󱁂` | | |
| revert | `revert` | `󰕌` | `󰕍` `󰋚` `󰦛` | `` |
| bisect | `bisect` | `󰍉` | `󰨰` `󰃻` | `` |
| am | `am 1/3` | `󰇮 1/3` | `󰇰` `󰶯` | `` |

### Recommendation

Icons for everything except the state. States are rare, so words are easier to recognize.

```
now    rebase topic rebase 1/3 ?1 +1
mix    rebase 󰘬 topic rebase 1/3 󰀦1 󰐕1
icons  rebase 󰘬 topic 󱓍 1/3 󰀦1 󰐕1
```

## Git state in p10k

### End result

The state goes right after the branch, tag or hash, in yellow (`%3F`). These use the current symbols and show only the git part, without the folder.

| Situation | Prompt |
| --- | --- |
| merge with a conflict | `master merge ?1 +3` |
| merge resolved, not committed | `master merge +4` |
| rebase, also interactive | `topic rebase 1/3 ?1 +1` |
| rebase started without a branch | `635fa06 rebase 1/3 ?1 +1` |
| rebase in a worktree | `tree topic rebase 1/3 ?1 +1` |
| cherry-pick | `master cherry-pick ?1 +1` |
| revert | `topic revert ?1 +1` |
| bisect | `635fa06 bisect` |
| am | `master am 1/3 ?1 +1` |
| nothing in progress | `master` |

### Plan

All changes go in `my_git_format` in `zsh/zsh/.p10k.zsh`.

1. Read the state from `VCS_STATUS_ACTION`. gitstatus already fills it in, including the steps, for example `rebase-i 1/3`.
2. Map its names to the ones above and keep the steps:

   | gitstatus | Prompt |
   | --- | --- |
   | `rebase`, `rebase-i`, `rebase-m`, `am/rebase` | `rebase` |
   | `cherry`, `cherry-seq` | `cherry-pick` |
   | `revert`, `revert-seq` | `revert` |
   | `merge`, `bisect`, `am` | unchanged |

3. Show the branch during a rebase. HEAD is detached then, so `VCS_STATUS_LOCAL_BRANCH` should be empty. Git keeps the name in `rebase-merge/head-name` or `rebase-apply/head-name` inside the git directory, as `refs/heads/topic`. If it doesn't start with `refs/heads/`, keep the tag or hash.
4. In a worktree, `.git` is a file that points to the real git directory. The function already reads it for the worktree name, so reuse that path in step 3.
5. Cut the branch name at 16 characters, as now.
6. Add the state after the branch, tag or hash and before the behind and ahead counts.
7. Check every row of the end result table in throwaway repos.

### Known difference

When picking or reverting several commits, PowerShell keeps showing the state after a conflict is committed by hand with `git commit`. gitstatus probably won't, because it relies on libgit2 to detect the state.

## Decisions

- [ ] Icons: mix, icons everywhere, or keep the current symbols
- [ ] Set: Material Design or Octicons
- [ ] Icons for the push remote counts
- [ ] Use the same icons in PowerShell (`profile.ps1` in the `pwsh` repo)
