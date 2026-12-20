# Local Snapshot Storage Contract

This document defines the durability contract for saved game progress. The
implementation is scheduled for Phase 4; Phase 0 establishes the contract so the
storage layer, tests, and application queue can be designed against it.

## Storage location

- Use `path_provider` to resolve the application support directory.
- Store two snapshot files in the same directory:
  - `game_snapshot_0.json`
  - `game_snapshot_1.json`
- Temporary writes use a sibling file in the same directory, for example
  `game_snapshot_0.json.tmp`.
- Unit tests inject a temporary directory; they do not depend on the platform
  plugin or a real app directory.

## Envelope

Every snapshot contains:

- `schemaVersion`
- `sequence` (monotonically increasing integer)
- `sessionId`
- `savedAt` (UTC ISO-8601)
- `session` (the complete game state)

The session includes puzzle, solution, givens, player entries, notes, hinted
cells, status, elapsed time, mistakes, hints used, and selection/UI state where
needed. Undo/redo history is not persisted in the MVP.

## Write protocol

- All writes go through a single-writer queue in the application layer.
- Only one file write is in flight at a time.
- If another save is requested while a write is in progress, keep only the
  latest pending snapshot; do not build an unbounded queue.
- Sequence values are assigned before enqueueing and never decrease.
- A snapshot is fully serialized and structurally validated before any file is
  touched.
- Choose the older/less recent valid slot as the write target. If both slots are
  empty, use slot 0.
- Write the complete JSON to a temporary file in the same directory, flush and
  close it, then replace the target slot.
- Replacing an existing target must be handled per platform. On platform
  families where replacing an existing file atomically is not supported, the
  implementation may delete the target and rename the temporary file. The other
  slot must remain valid throughout.
- If writing, flushing, or replacing fails, delete the temporary file, leave the
  target untouched, return a failure, and keep the previous valid snapshot.
- The application must not crash or stop gameplay because a save failed. It
  should surface a non-blocking warning and retry on the next checkpoint.

## Read protocol

1. Read both slot files independently.
2. Reject missing, unreadable, malformed, or structurally invalid files.
3. Validate schema version, sequence, session ID, array lengths, digit ranges,
   givens/solution consistency, status, counters, and elapsed time.
4. Select the valid snapshot with the highest sequence.
5. If the newest is invalid, fall back to the other valid slot.
6. If both are invalid, report no active game. Do not crash and do not load a
  partially written temporary file.
7. A restored session with status `playing` must be presented as `paused`.
   Completed sessions remain completed.
8. Undo/redo history is empty after restoration in the MVP.

## New Game, Win, and Restart

- These are terminal state transitions and must write the new state to both
  slots, not just one.
- A new game session has a new `sessionId` and a higher sequence than the old
  session.
- If one of the two terminal writes fails, the other valid write must still make
  the new state recoverable. If both fail, the previous valid slot remains; the
  application reports the failure instead of pretending the new game was saved.
- This prevents a later fallback from resurrecting an old game session after the
  player has confirmed a new game.

## Required failure tests

- Round-trip save and load preserves all persisted fields.
- A truncated or malformed newest slot falls back to the other slot.
- A partially written temporary file is ignored.
- A failed temporary write leaves the previous slot intact.
- A failed replacement leaves the previous slot intact and returns a failure.
- Concurrent save requests are coalesced and the latest state wins.
- Sequence numbers never move backwards and stale writes cannot overwrite newer
  state.
- New Game writes both slots and an old session is not restored.
- Win and Restart preserve the terminal state across reload.
- Both slots corrupt: the app starts cleanly and reports the problem.
- Unknown schema version: the app does not crash and does not load the data.
- Restore of a playing session is paused; no offline time is added.
- Simulated process death (discard in-memory state, reload from files) restores
  the last valid snapshot.
- Actual file operations are tested with a temporary directory on the host
  platform; Windows replacement behavior is covered by an injectable file
  operations abstraction or a platform-specific test.
