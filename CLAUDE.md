# koka (stdlib fork) — notes for agents

## Project links

- Nextcloud Tasks: tag `Project-KokaStandardLibrary` in the list "Combined" (the
  `nextcloud-tasks` MCP server). Filter by this tag for this project's tasks, and give it to
  any task you create for this project. Other tags in that list belong to other projects or
  the owner's personal life: leave those tasks alone.
- Earlier conversation (from the Mac, 2026-10-29 to 11-22, ~7,600 messages):
  `~/Transcripts/koka/` as Markdown (grep it rather than reading it whole), or resumable with
  `claude --resume` from this folder.
- Claude's memory for this folder (`koka-stdlib-fork-workflow.md`) holds the detailed build,
  test, CI and Windows notes from that work. Read it before building or testing.

## What this is

The owner's fork of koka-lang/koka, filling gaps in the standard library for their own use.

- Work happens on the **`stdlib`** branch (jj; `origin` = pj/koka). The default branch is
  upstream's and has none of this work.
- `upstream` (koka-lang/koka) is fetch-only: its push URL is set to `DISABLED` on purpose. No
  upstream contributions, PRs or upstream-oriented preparation.
- Progress and the status table: `doc/stdlib-gap-analysis.md`, section 8.
- Commits are made with jj and kept local; push `stdlib` only when the owner says.

## On this VM (Linux) rather than the Mac

The memory notes were written on macOS. Differences here:

- Linux is what CI's main jobs run, so Linux-only failures seen in CI reproduce here.
- `timeout` exists (no need for the `perl -e 'alarm N; ...'` workaround).
- `--fasan` programs hung on macOS (mimalloc, per memory); untested here, they may work.
- The VM doesn't sleep, so timer-based tests aren't skewed by the Mac sleeping overnight.
- Windows-only issues still need CI (or the MinGW/clang-cl reproduction tricks in memory).

## First build on a fresh machine

Run `nix develop -c cabal update` once before the first `cabal build`: without the Hackage
index, cabal fails with "unknown package: text-rope". After that, `nix develop -c cabal build exe:koka`
took ~10 minutes on this VM (2026-12-09).

Run `git submodule update --init --recursive` too, for `kklib/mimalloc`. Without it the
compiler builds fine but *every* C backend compile fails at `kklib/include/kklib.h:369`
with "fatal error: ../mimalloc/include/mimalloc.h: No such file or directory", and Koka's
error printer then emits unbounded blank indented lines — one failing run produced a 2 GB,
500-million-line log and was OOM-killed. Check with `git submodule status`: a leading `-`
means it isn't checked out. If a test run dies at ~10 minutes with exit 137, check this
first rather than suspecting the test harness's memory use.

## Running the test suite here

`$SCRATCH/run-suite.sh` wraps `cabal run koka-test`, putting `zip`/`unzip` on PATH (needed by
`test/lib/zip1` and `compress1`, absent from both the system and the dev shell) and filtering
whitespace-only output lines as a guard against the spew above. Use `--seq` on this VM: the
harness is built `-with-rtsopts=-N` and otherwise forks six compilers at once, which doesn't
fit alongside other memory users. Sequentially the C suite takes ~17 minutes (520 examples).
