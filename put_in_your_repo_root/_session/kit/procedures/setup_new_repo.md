# Procedure: Set Up a New Repository

One-off. Read only when doing it.

1. The user copies the kit into the repository root: `.start.md`,
   `CLAUDE.md`, `AGENTS.md`, `_session/`. Nothing else: the kit brings no
   `README.md`, `.gitignore` or `.gitattributes` of its own, so nothing
   of the project is overwritten.
   A `CLAUDE.md` or `AGENTS.md` exists already: do not overwrite it; its
   first line becomes the kit's line ("Before anything else, read
   `.start.md` and follow it."), the rest stays.
2. `.gitignore` and `.gitattributes`: question 6 of the project survey
   decides. "Add" means: the block of `templates/gitignore_block` and of
   `templates/gitattributes_block` is appended to the file, or the file
   is created from it. Existing lines stay.
3. `README.md`: none yet, it is created from `templates/readme.md`. One
   exists: keep it and add the section "Working Files" of that template.
   Read a file before proposing to copy or apply it.
4. Session start. The start script reports `TODO` lines for the two
   surveys.
5. T001: `surveys/project_survey.md`. T002: `surveys/user_survey.md`.
6. Create the folders the answers need: `_external/` (transfer inbox),
   `_session/this_repo/transfer/`, `_session/this_repo/releases/`.
7. With the user's word: run `tools/check.ps1`. Fix what it reports or
   open a task per finding.
8. Tell the user about the three hooks (`tools/hooks/readme.md`: journal
   stamp, session start, topic reminder). Installing them is the user's
   step, once per machine. Whether they are installed
   is noted in `_session/user/user.md`, "Machines", not in `baseline.md`.
   With the hooks: once the user has checked the kit, with the user's
   word, run `tools/trust.ps1 -Expect <fingerprint>` with the fingerprint
   of the kit's version from its public README, "Kit Versions" (the
   session start hook then runs the kit only while it is unchanged).
9. Say what is uncommitted. The first commit is the user's.
