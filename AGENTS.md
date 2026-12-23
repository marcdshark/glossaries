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

## How we work

1. One ticket at a time, in the order of what is unblocked. What the owner reports about the running app goes first.
2. An agent builds it, test-first where there is logic without UI. A different agent reviews it, and the real problems are fixed.
3. The ticket gets a comment: what was checked, how, and what was not. Then it is pushed to `main`.

## Agent skills

The skills we use are in `.claude/skills/`: `grilling` and `grill-with-docs` to think a plan through, `domain-modeling`, `to-spec` and `to-tickets` to write it down, `triage`, and `implement`, `tdd` and `code-review` to build it. They are unchanged copies from [mattpocock/skills](https://github.com/mattpocock/skills) 1.3.1, MIT licensed.

### Issue tracker

Specs and tickets are local Markdown files in `.scratch/`, which git ignores. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default labels. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/` at the root. See `docs/agents/domain.md`.
