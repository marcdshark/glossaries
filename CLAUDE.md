# Glossaries

- `glossaries/<area>/<domain>.md`: the glossaries.
- `app/`: a macOS app that shows a glossary while you dictate. Read `docs/FLOW.md` before changing what the user sees.
- `docs/`: the user flow, the brand and notes for agents.

This repo is public. Tickets, screenshots and drafts stay in `.scratch/`, which git ignores. Never name private repos, people's details or local paths in a file or a commit.

## Build

Run these in `app/`:

- `./build.sh` builds and signs `build/Glossaries.app`; `./build.sh --run` also starts it.
- `swift test` runs the tests. They read the real glossaries in `glossaries/`; set `GLOSSARIES` to use another folder.
- `app/Sources/GlossariesCore` holds the logic without UI, `app/Sources/Glossaries` the app. All words on screen are in `Words.swift`.

## Agent skills

### Issue tracker

Specs and tickets are local Markdown files in `.scratch/`, which git ignores. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default labels. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/` at the root. See `docs/agents/domain.md`.
