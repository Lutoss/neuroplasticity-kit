# Situation Rules: Hardware and Bench

Kit file, identical in every project, changed only through the kit. Read
before flashing, bench work, wiring or bringing up new hardware. `core.md`,
Hard Rules 2 and 3 apply first.

- Flashing or writing to a device: ask first, every time, until the user
  says otherwise. Read-only access (an ID, a log, a register) also talks
  to hardware (Hard Rule 3): ask once per session and device.
- Before every flash name the image (file, version, hash) and the target
  (board, revision, serial number, port); the user confirms.
- Record every flash and every backup in the task: device, image, hash,
  date.
- Flash only images the owner of the device handed over, or images built
  here from a committed state (`rules/release.md`).
- A read-back image can hold credentials (Wi-Fi, keys): it stays ignored
  by git until it was inspected, and is never committed unread.
- Before every bench step say what the user has to do (hold, switch, plug,
  press). Never poll hardware silently.
- After a flash say what was flashed and what the user must do next (e.g.
  power cycle).
- One change per flash, so each result has one cause.
- Bring new hardware or components up one at a time.
- Write explicit regions only. Never a merged image and never an erase that
  can wipe stored keys, calibration or logs.
- Take a backup image before the first write; it is the way back.
- Production tooling: list its single points of failure with their
  spares.
- A chemical (potting compound, solvent, flux): read its safety data
  sheet before the first use.
- Wiring and hardware design are drawings (schematic with real symbols,
  wire colours), not text.
- Same orientation in every block of a drawing. Never mirror a block to
  make the drawing fit; move the notes instead.
