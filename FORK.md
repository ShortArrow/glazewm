# ShortArrow/glazewm

This is ShortArrow's fork of [glzr-io/glazewm](https://github.com/glzr-io/glazewm).

## What the fork is for

The fork works towards these four aims. No difference on main serves them yet.

1. When the desktop's own UI or another program's UI freezes, GlazeWM is not dragged along.
2. GlazeWM itself does not become busy.
3. GlazeWM does not crash.
4. If GlazeWM crashes all the same, it leaves a log that says where.

## What it does not take in

New features, changes of behaviour or configuration, and anything that serves none of the four points above. Those belong upstream at glzr-io/glazewm. Exceptions: fixes for published security advisories in any dependency in Cargo.lock, and this fork's own CI.

#3 and #9 were merged before this policy was written; they stay until upstream has the same change.

## How upstream changes come in

upstream main is merged into this fork's main with a merge commit (no rebase, no force push). When upstream ships the same fix as a difference listed below, the fork takes upstream's version and the line is removed.

## Differences from upstream on main

- [#1](https://github.com/ShortArrow/glazewm/pull/1) bumps bytes 1.10.1 -> 1.11.1 (RUSTSEC-2026-0007).
- [#11](https://github.com/ShortArrow/glazewm/pull/11) bumps time, tracing-subscriber and rand to versions that fix published advisories.
- [#12](https://github.com/ShortArrow/glazewm/pull/12) bumps tray-icon 0.21 -> 0.29 (and with it muda 0.17 -> 0.22, the tray menu) so glib, used only on Linux, leaves the advisory range.
- [#9](https://github.com/ShortArrow/glazewm/pull/9) quotes the exe path in the run-at-startup registry value on Windows; an existing unquoted value is not rewritten; turn the setting off and on again to replace it.
- [#3](https://github.com/ShortArrow/glazewm/pull/3) drops a redundant borrow in a format! argument (clippy).
- [#10](https://github.com/ShortArrow/glazewm/pull/10) moves the macOS lint out of pull requests into its own workflow (main, weekly, manual) and limits push-triggered lint to main (fork CI only).