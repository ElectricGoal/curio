# Contributing to Curio

Thanks for helping. Bug reports and small, focused pull requests are the most useful.

## Build and run

You need an Apple Silicon Mac, macOS 14 or later, Xcode 26.4 or later with its Metal toolchain (`xcodebuild -downloadComponent MetalToolchain`), and [`uv`](https://docs.astral.sh/uv/) for the one-time model conversion.

```bash
bash scripts/convert-models.sh   # once: prepares the search models (about 2.4 GB download)
bash scripts/launch.sh           # builds and opens dist/Curio.app
```

Always go through `scripts/` (or `source scripts/env.sh` first): it keeps caches and downloads inside the checkout. [CLAUDE.md](CLAUDE.md) describes the architecture.

## Test

```bash
bash scripts/check.sh            # tests, release build, signature check, app self-test
bash scripts/check.sh --e2e      # also the end-to-end test with the real default model
```

Model-accuracy tests skip themselves until the models are converted. CI runs `swift test` on every pull request.

## Pull requests

- One change per pull request, with a short description of what and why.
- `bash scripts/check.sh` passes; add or update a test when you change behaviour.
- Colours go in `CurioKit/Palette.swift` and spacing/type in `Curio/Theme.swift`; user-facing text says "Curio".
- Screenshots for any visible change.
- No new dependencies without discussing it in an issue first.

By contributing you agree that your work is released under the [MIT licence](LICENSE).
