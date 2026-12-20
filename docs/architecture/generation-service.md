# Puzzle Generation Service

`PuzzleGenerationService` runs one Sudoku generation call on a worker isolate.
It keeps `GameController` and the UI unaware of isolate ports, transport DTOs,
and watchdog mechanics.

## Layers

| Layer | File | Responsibility |
|---|---|---|
| Application | `lib/application/generation/puzzle_generation_service.dart` | Request, task, outcome types and the service interface |
| Infrastructure | `lib/infrastructure/generation/isolate_puzzle_generation_service.dart` | `Isolate.spawn`, lifecycle, cancellation, watchdog, cleanup |
| Infrastructure | `lib/infrastructure/generation/generation_messages.dart` | Sendable request/response DTOs and board encoding |

The application contract depends on Domain types (`GenerationConfig` and
`GeneratedPuzzle`). Domain never depends on this service or on `dart:isolate`.

## API

```dart
final task = service.start(
  PuzzleGenerationRequest(seed: 123, config: config),
);

final outcome = await task.result;
```

`start` returns immediately. The caller can call `task.cancel()` at any time.
`dispose()` releases every remaining worker.

## Lifecycle

```text
start()
  -> create one lifecycle port and the watchdog timer
  -> Isolate.spawn(onError: port, onExit: port)
  -> worker generates with the normal SearchBudget
  -> Isolate.exit(replyPort, response)
  -> main isolate validates the DTO and completes the task
  -> lifecycle port, timer, and isolate are released
```

The worker uses the same `SudokuGenerator` as the direct path. `maxSearchNodes`
is still unset by default; the service does not change that policy.

## Result/exit ordering

A task uses **one** port for the worker result, uncaught errors, and the exit
notification. `Isolate.exit` sends the result on that port before the isolate
terminates; the exit notification is the final `null` message generated at
termination. Messages from one isolate to one port are delivered in order, so a
result is always handled before the `null` exit notification. The task does not
rely on a timer or a grace period to win this race.

This is the same lifecycle pattern the Dart SDK uses in `Isolate.run`
(`bin/cache/dart-sdk/lib/isolate/isolate.dart`): `onError`, `onExit`, and the
final result share a single result port, and `null` means "terminated without
sending a result". The service additionally sets `settled` synchronously before
completing the task, and `_release` is idempotent, so no late lifecycle message
can settle the same task twice.

When a result arrives, the service settles immediately and kills the worker if
it is still alive. It does not wait for `onExit`, so a worker that sends a
result and then keeps running cannot delay or invalidate success.

## Cancellation

Cancellation is a real isolate kill:

```dart
task.cancel();
```

A cooperative message cannot interrupt a synchronous backtracking or logical
search. Killing the worker is therefore the only reliable cancellation. The
task completes with `PuzzleGenerationCanceled`, and the lifecycle port and
watchdog timer are released.

## Watchdog

The service watchdog defaults to `config.timeLimit + 5 seconds`. A request may
override it with `watchdogTimeout`. If the worker does not return in time, the
service kills it and returns a `PuzzleGenerationFailed` with
`watchdogTimeout`.

The domain budget remains the primary limit. The watchdog exists for a stuck or
crashed isolate that no longer observes its cooperative budget.

## Failure mapping

| Event | Outcome |
|---|---|
| Domain `attemptsExhausted` | `PuzzleGenerationFailed(attemptsExhausted)` |
| Domain `timedOut` | `PuzzleGenerationFailed(timedOut)` |
| Domain `searchBudgetExhausted` | `PuzzleGenerationFailed(searchBudgetExhausted)` |
| Watchdog expiry | `PuzzleGenerationFailed(watchdogTimeout)` |
| Uncaught worker error (`onError` list) | `PuzzleGenerationFailed(workerError)` |
| Exit without a result (`onExit` null) | `PuzzleGenerationFailed(workerExited)` |
| Unknown or malformed response | `PuzzleGenerationFailed(invalidResponse)` |
| Service disposed with tasks running | `PuzzleGenerationFailed(serviceDisposed)` |

The main isolate validates every success response: board syntax, puzzle
validity, solved solution, and givens that match the solution. A bad response is
never returned as a puzzle.

## Resource cleanup

- Each task owns one `RawReceivePort` that carries the result, errors, and the
  exit notification.
- The watchdog timer and the port are released when the task settles.
- `_release` is idempotent and removes the task from the active map before
  completing its `cleaned` future.
- `dispose()` settles all active tasks, kills their isolates, and waits for their
  ports to close.
- Starting a task after disposal throws `StateError`.
- A spawn failure, including an unsendable worker argument, settles the task
  with `workerError` and releases the port.

## Platform scope

This service uses `dart:isolate` and is intentionally native-only. Web support
is outside the current scope. Domain and the service interface remain
platform-agnostic; only the infrastructure implementation imports isolates.

## Tests

- `test/unit/infrastructure/generation/generation_messages_test.dart` covers DTO
  round-trips and malformed responses.
- `test/unit/infrastructure/generation/isolate_puzzle_generation_service_test.dart`
  covers success, domain failure mapping, cancellation before and during a
  worker, watchdog, `onError`, `onExit`, invalid responses, spawn failure,
  disposal with one and several tasks, result-before-exit ordering, a worker
  that sends a result and keeps running, late cancellation after success,
  concurrent tasks, and a Windows-only isolate run.

