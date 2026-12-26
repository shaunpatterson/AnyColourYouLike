# Contributing

Bug reports from real iPads and Apple Pencils are the most useful thing right now. [docs/TESTING.md](docs/TESTING.md) lists what has not been tried on hardware.

## Set up

You need a Mac with Xcode 26 (the Command Line Tools alone cannot build the app) and Homebrew.

```bash
make setup
make check
```

`make setup` also installs the git hooks, which run the same checks as CI.

## Before you open a pull request

- `make check` passes: formatting, SwiftLint, the OpenGrep rules, habit-hooks, all tests and the 85% coverage floor.
- `make e2e-ipad` passes if you changed anything under `Sources/AnyColourUI`.
- New behaviour has a test that would fail without it.
- A new feature is in the README feature list with a picture from its iPad UI test (`scripts/screenshots.sh`).
- Boards saved by earlier versions still open: new fields in the model are optional.
- No third-party dependencies without discussing it first.

The full coding rules, for people and coding agents alike, are in [AGENTS.md](AGENTS.md).

## Licence

Contributions are accepted under [Apache-2.0](LICENSE). Don't copy code from GPL projects into this one.
