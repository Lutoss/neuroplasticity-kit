# Situation Rules: Release and Shipping

Kit file, identical in every project, changed only through the kit. Read
before a release, before a unit ships and before a package is sent.

- What has shipped cannot be fixed by us. Anything that can reach a shipped
  unit (firmware, update, licence, storage, calibration) is proven on a
  test unit first, in the exact state the shipped units are in, update path
  included, and must be fail-safe. When in doubt, do not ship it.
- Before a release: the full test, the release check as a user
  (`rules/testing.md`) and the fixed regression set of known faults.
- Log every unit that leaves, before it ships: build, state, what went with
  it, how, date. In the task and in the journal.
- A sent package is never changed again. One folder per send,
  `_session/this_repo/transfer/<timecode>_<what>/` (tracked), the sent
  archive beside it (ignored). A new send gets a new folder.
- Release binaries: `_session/this_repo/releases/<timecode>_<version>/`
  (ignored), published as a release of the online repository. Keep only
  builds that were deployed and that the user approves.
- Build a release only from a committed state with a clean working tree.
  Record the commit hash with the release, in the task and in the
  journal.
- Making a private repository public cannot be undone. Before: review
  the files and the whole history for secrets, customer data, offers,
  prices, licence codes and personal data (secret patterns, a word list).
  Findings are removed from the files and from the history, or the
  history starts anew. The user decides and switches the visibility.
- The public part of a private repository is exported by an explicit
  list, never by copying everything; what is held back is named.
- Without a remote: the folder in `releases/` plus a record in
  `_session/this_repo/transfer/<timecode>_<what>/` (what, to whom, how) is
  the publication.
- Work on the next version stays uncommitted until the user has seen it.
