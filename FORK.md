# ShortArrow/glazewm

This is ShortArrow's fork of [glzr-io/glazewm](https://github.com/glzr-io/glazewm).

## What the fork is for

The fork works towards these four aims.

1. When the desktop's own UI or another program's UI freezes, GlazeWM is not dragged along.
2. GlazeWM itself does not become busy.
3. GlazeWM does not crash.
4. If GlazeWM crashes all the same, it leaves a log that says where.

## What it does not take in

New features, and changes of behaviour or configuration that serve none of the four points above. Those belong upstream at glzr-io/glazewm. Exceptions: fixes for published security advisories in any dependency in Cargo.lock, and this fork's own CI.

#3 and #9 were merged before this policy was written; they stay until upstream has the same change.

## How upstream changes come in

upstream main is merged into this fork's main with a merge commit (no rebase, no force push). When upstream ships the same fix as a difference listed below, the fork takes upstream's version and the line is removed.

## Differences from upstream on main

- [#14](https://github.com/ShortArrow/glazewm/pull/14): a panic writes its thread, file and line to errors.log, a panic on the WM thread ends the process instead of leaving it idle, and a border colour such as '#fff' is reported as a config error instead of panicking. Serves aims 3 and 4.
- [#9](https://github.com/ShortArrow/glazewm/pull/9): the run-at-startup entry on Windows quotes the path to GlazeWM, so a path with spaces is not ambiguous. An entry made before stays as it was until the setting is turned off and on again.
- [#12](https://github.com/ShortArrow/glazewm/pull/12): the tray icon and its menu come from a newer library, which moves glib (used only on Linux) past a published advisory.
- [#1](https://github.com/ShortArrow/glazewm/pull/1), [#11](https://github.com/ShortArrow/glazewm/pull/11): dependencies with published advisories are on fixed versions. No source change.
- [#3](https://github.com/ShortArrow/glazewm/pull/3): a lint fix. Build only.
- [#10](https://github.com/ShortArrow/glazewm/pull/10): the fork's own CI runs the macOS lint on main and weekly, not on pull requests. CI only.
