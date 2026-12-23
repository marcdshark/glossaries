# glossaries

Glossaries for different domains, and a small Mac app that shows them while you dictate to your agent. Keep one open while you talk: the right terms prime your agent to think like an expert in that domain.

## The glossaries

91 domains, one file each, in a folder per area: `glossaries/<area>/<domain>.md`.

```
# Domain
- Term: Definition, readable in one line.
```

## The app

Press your dictation key and your notes appear on top of whatever you are doing. Move your mouse away and they turn into a ghost you can work through. Press again and they are gone.

It is being built in public and is not finished: there is no download yet. To try it, you need a Mac with macOS 14 or later and Xcode:

```
app/build.sh --run
```

It asks for one permission, Input Monitoring, to notice your dictation key. It never saves or sends what you type or where you click.

What it should do is written down in [docs/FLOW.md](docs/FLOW.md), and where the brand is going in [docs/BRAND.md](docs/BRAND.md).
