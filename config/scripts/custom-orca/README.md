# custom-orca

A fork of [stablyai/orca](https://github.com/stablyai/orca) for one Linux x64 host. The laptop keeps the
official desktop app; only the server (`orcad`) it uses over SSH is replaced.

## Differences

- **Short Claude hooks.** On POSIX hosts each `~/.claude/settings.json` hook and the status line is one short
  command, not the 3.4 KB cross-platform wrapper. Restarts write the same text, so the file no longer grows.
- **Linux only.** Generated hook scripts read `/proc` and have no macOS branch. `linux-only.sh` removes standalone
  macOS files. The full tree, macOS included, is kept only on the remote as `macos/v<version>`. macOS modules
  that shared code imports stay, because removing them would conflict with every upstream release.
- **Fewer input tokens.** In terminals, Orca's only text in the model's input is the `PostCompact` command, which
  Claude adds after `/compact`; it is as short as Orca's own ownership check accepts.
- **No replacement by the desktop.** The activation record's app version is `9999.0.0+custom.<version>`.
  Official desktops then report "runs a newer version" and connect without updating the server.
  **Force** update in the desktop still replaces it.

## Build and install

`build-server.mjs` overlays this checkout's JavaScript on the official server package of the same release and
checks its SHA-256. `install-server.sh` stops the active server, backs up `~/.orca`, and starts the new one.
It refuses while Orca terminals are running.

## Taking upstream releases

1. `upstream-review.sh` shows the newest stable release and what it changes near these patches.
2. Push the short-hook patch on the new tag as `macos/<new-tag>`, without a local branch.
3. Create `custom/<new-tag>`, rebase the patches without the removal commit, and drop any that upstream made
   unnecessary. Then run `linux-only.sh` and commit its result by itself.
4. Run the hook tests, build, install.

Update soon after the laptop app does: a much newer desktop may need a newer server protocol.
