# Glossaries

**The right word, right when you need it.** A small Mac app that shows your notes while you dictate to an AI.

![The app over a code editor: a glass panel with eight terms about agent orchestration, each with a short explanation](docs/images/notes.png)

You know what you want, but not what the experts call it. So you describe it, and your agent guesses. Say the expert's word instead, and it knows exactly what you mean.

Press your dictation key and your notes appear. Glance, talk, press again, and they are gone.

## What it does

**It gets out of your way.** Move your mouse and the panel turns into a ghost: only the terms stay, and you can read what is behind them. Move over it and it is back.

![The same panel as a ghost: only the terms remain, floating over the code](docs/images/ghost.png)

- **Works next to your dictation app.** It only notices the key you already press. Your keyboard stays where you are typing.
- **Switch topic in one click**, or swipe sideways.
- **Find any term** by typing a few letters.
- **91 topics to start with**, from typography to type systems.
- **Your notes are plain files.** Add your own, and they show up by themselves. [This is how a file looks.](docs/GLOSSARY-FORMAT.md)

## Install

There is no download yet. The app is being built in public, and the first release will appear under [Releases](https://github.com/marcdshark/glossaries/releases).

You can already build it yourself. You need macOS 14 or later and Xcode:

```sh
git clone https://github.com/marcdshark/glossaries
glossaries/app/build.sh --run
```

Then show it where the notes are: click the book icon in the menu bar, then **Choose Folder…**, and pick the `glossaries` folder inside the one you just downloaded.

## Privacy

macOS asks you to allow one thing, **Input Monitoring**, so the app can notice your dictation key. It also notices your mouse, so the panel can get out of the way. It never saves or sends what you type or where you click.
