# AGENTS.md

Rules for coding agents and contributors. Read [docs/architecture.md](docs/architecture.md)
first: it has the code layout, the facts measured on the real devices and the
macOS permission model.

## Scope

- macOS 13+, Bluetooth LE, one MX Keys S and one MX Master 4.
- Do not add other models, receivers, operating systems or Logi Options+
  coexistence unless asked. Notes for forks go in `docs/architecture.md`.
- Two versions, one codebase: the background agent and the menu bar app. Shared
  behaviour belongs in `LogiAgent`, never in one executable.
- No third-party dependencies. Foundation and IOKit, plus Carbon (the `keys`
  diagnostic only) and AppKit and ServiceManagement (the menu bar app only).

## Never break these

- The mouse goes first. The keyboard moves only once the mouse is confirmed gone.
- Never send ChangeHost after the send window, or after a wall-clock jump shows
  the Mac slept.
- Never divert, remap or suppress the Easy-Switch keys or the mouse's own button.
- Write only the current host's slot name. Never write other slots, delete hosts
  or touch pairing.
- Never cycle to a slot whose pairing could not be read.
- Never let both versions run together: both would act on one press.
- Always resolve feature indexes with root `getFeature`. Never hardcode one.
- Every failure gets its own exit code and a one-line reason.

## Code

- Protocol logic and state machines live in `LogiCore` as functions over values,
  with I/O injected (`Exchange`, `Clock`). Only `LogiHID` touches IOKit.
- `LogiAgent` reaches the Mac only through `System`, so tests can replace it.
- Short names that match existing vocabulary (`link`, `plan`, `push`, `leg`,
  `report`, `slot`).
- Comments state a constraint, a why or a hardware fact the code can't show.
- Error strings: what failed, the offending value, what to do. No "unable to" or
  "an error occurred".

## Build and test

```bash
swift test                                # all logic, no hardware
scripts/build.sh                          # background agent: universal, signed, zipped in dist/
scripts/build.sh logitech-switcher-menu   # the same for the menu bar app
```

- CI runs the tests, a universal build and a syntax check of the scripts.
- Fixtures are recorded from real devices. Host names in them use Futurama names.
  Never commit real host names, serials, usernames or emails. Scrub a new fixture
  the same way and keep each name's byte length, so the chunk layout stays valid.
- Switching can't be checked in CI or in a sandbox without Input Monitoring. Say
  what needs a person with the hardware rather than claiming it works.

## Docs

- `README.md` stays short and friendly: what it is, how to get it, where to read more.
- Detail goes in `docs/`, written in ASD-STE100 Simplified Technical English:
  active voice, one instruction per sentence, at most 20 words for an instruction
  and 25 for a description.
- A changed setting, command, exit code or script needs its doc changed too.

## Release

1. Set the version in `Sources/LogiCore/Version.swift` and merge to `main`, which
   only takes squash or rebase merges.
2. From a clean checkout of `main`, run both builds.
3. Tag that commit `v<version>` and attach both zips to a GitHub release. Say in
   the notes what was not tested on hardware.

Sign every release with the same certificate, or users lose their Input
Monitoring grant.
