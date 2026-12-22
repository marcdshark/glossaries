# Glossaries panel

A macOS app that shows a glossary while you dictate. This branch holds only the app; `main` holds only the glossaries. Read `FLOW.md` before changing what the user sees.

## Build

- `./build.sh` builds and signs `build/Glossaries.app`; `./build.sh --run` also starts it.
- `swift test` runs the tests. The 91 real glossaries are read from `~/glossaries`; set `GLOSSARIES` to use another folder.
- `Sources/GlossariesCore` holds the logic without UI, `Sources/Glossaries` the app. All words on screen are in `Words.swift`.

## Agent skills

### Issue tracker

Specs and tickets are local Markdown files in `.scratch/`, which git ignores. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default labels. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/` at the root. See `docs/agents/domain.md`.
