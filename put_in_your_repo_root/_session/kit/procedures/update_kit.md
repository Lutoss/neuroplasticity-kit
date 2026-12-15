# Procedure: Update the Kit of a Repository

One-off per update. Read only when doing it. The kit master is where new
versions come from: the kit's public repository (`put_in_your_repo_root/`),
or a copy the user names.

Nothing local may get lost, and the new kit arrives byte for byte.

## Before

1. This is a task in that repository. Ask the user first; name the old
   and the new version.
2. The working tree should be clean. Dirty files that are not ours: name
   them and ask.
3. Check the old kit against its own manifest (`tools/check.ps1`, "kit
   file differs from the manifest", or the report of `tools/trust.ps1`).
   A local change is listed, written into
   `_session/this_repo/kit_proposals.md` (it is a finding), and the user
   decides whether it is carried over into the new kit. Nothing local is
   dropped silently.

## Steps

4. With the user's word, get the new kit (download, clone or pull of the
   master). Read the fingerprint of its version in the README of the
   public repository, table "Kit Versions".
5. Replace `_session/kit/` as a whole: remove the old folder, copy the new
   one. Never merge file by file. Copy `.start.md`, `CLAUDE.md` and
   `AGENTS.md` when they changed; an existing `CLAUDE.md` or `AGENTS.md`
   of the project only gets the kit's line on top.
6. Compare the copy byte for byte with the source (a git tree hash, or a
   `diff` without ignoring line ends). On Windows a copy through git can
   turn LF into CRLF; the manifest and `kit_trust` hash with CRLF made LF
   and do not see it. `_session/kit/license` must stay byte for byte.
7. `.gitignore` and `.gitattributes`: compare their kit blocks with
   `templates/gitignore_block` and `templates/gitattributes_block`;
   replace the block, keep every project line.
8. Read the notes of the new version (its commit message, the README
   table): steps the version asks of a project, for example originals
   left in `_external/<sub>/` to be filed.
9. With the user's word: `tools/trust.ps1 -Expect <fingerprint>`, then
   `tools/check.ps1`. Fix what it reports, or open a task per finding.
   `trust.ps1` says "the installed copy differs": with the user's word,
   `tools/hooks/install_guard.ps1`.
10. Journal line with the old and the new version. Close the task. The
    change stays uncommitted until the user commits.
