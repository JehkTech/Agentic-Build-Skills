# Committing to the suite branch without disturbing a shared checkout

A shared E2E checkout may be held by other sessions on a different branch (e.g. `chore/...`) with
their own uncommitted files. You must not switch branches around someone else's work. Two cases:

**Tree clean and on the right branch:** just work in place.

**On another branch, or dirty with another session's files:** use a throwaway worktree on the
suite branch, commit+push there, then remove it. This leaves their checkout untouched.

```bash
SUITE=/abs/path/to/<e2e-suite>
WT=/abs/path/to/e2e-wt                 # a sibling path, not inside the checkout
BRANCH=<suite-branch>                  # the branch the suite tests live on
cd "$SUITE"
git fetch origin "$BRANCH"
git worktree add "$WT" "$BRANCH"
cd "$WT" && git pull --rebase origin "$BRANCH"
```

### The two symlink gotchas (a fresh worktree can't run the tooling without these)

A worktree is a clean checkout: it has **no `node_modules`** and **no env file** (both
gitignored). Playwright `--list` and the doc generators load `playwright.config.ts`, which reads
your env file, and need the real `node_modules`. Symlink both from the main checkout — with
**absolute** paths (a relative path silently points at the wrong dir if the checkout is nested):

```bash
ln -s "$SUITE/node_modules" "$WT/node_modules"
ln -s "$SUITE/.env.<env>"   "$WT/.env.<env>"
test -x "$WT/node_modules/.bin/playwright" && echo OK   # sanity-check the symlink resolves
```

Then run the local binary, never `npx` (npx may fetch a different Playwright that can't resolve
the config): `node_modules/.bin/playwright test --list -g "@<KEY>"`.

### Clean up

Commit by explicit path, `git pull --rebase`, push, then remove the worktree (force, because of
the untracked symlinks) and delete any stray untracked copy you left in the main checkout:

```bash
cd "$SUITE" && git worktree remove "$WT" --force
# the commits are on the suite branch (local ref + origin); no temp branch to merge back.
```

Tell the user in one line that you used a worktree and that it's removed.
