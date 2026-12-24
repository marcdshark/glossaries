# User flow

Status: flow agreed on 2026-12-22. Branding is still open. Where this differs from issue #1, this file is newer.

## The idea

An exam where you may bring your notes. While you dictate to an AI, a glass panel shows the glossary for your topic, so you say the expert's word instead of describing it. It does not record, transcribe or use AI. It shows Markdown files at the right moment.

The test for every decision: can you find the right word in about a second, mid-sentence, without the panel getting in your way?

## Rules

1. **You keep working while you talk.** Many people press to start and press to stop, and they click, type and switch apps in between. The panel never takes your keyboard, except in search, and in the setup while it waits for your dictation key.
2. **No shortcut conflicts.** The app ships with no global shortcuts. Everything works by click. Shortcuts are optional, chosen by the user, and refused if macOS already uses them. The app only listens to the dictation key; it never blocks it.
3. **Plain words.** Every sentence in the app makes sense to someone who has never heard of Markdown, repos or permissions.
4. **Your folder is yours.** Glossaries are plain files. The app never overwrites one you changed, and changes nothing in your folder unless you click. It goes online only to check for and download our glossaries, and sends nothing about you or your files.

## Flows

### 1. First open

Four steps, one at a time, in the panel itself. Four dots show how far you are, and an arrow at the top left goes back.

1. **Choose your glossaries.** Two options:
   - **Use ours**: puts all our glossaries in a new folder that is yours, `~/Glossaries`, in a few seconds. If there is anything with that name, the folder is called “Glossaries 2”. “See Them Online” lets you look at them first. You go on right away, while they download.
   - **Make your own**: copies a message to send to your agent. The agent asks which topics you want and whether you already have notes to point it at. It turns them into glossaries, which appear here as it writes them. Once you have pasted it, click “Next” and go on while your agent works. If ours were still downloading, that stops, so there is only one folder.

   “I Already Have Glossaries…” is a quiet line below these two, for someone who has a folder. If there are none in it, the panel says so and you stay here.
2. **Press your dictation key.** The panel shows its name. Then say whether you press it to start and to stop, or hold it while you talk. If it is the wrong one, press another. A dictation app that starts when you press a key twice does not work with the panel yet, and the panel says so if you wait.
3. **Allow the permission.** One macOS permission, with one sentence on why, and a button to the right place in System Settings. The panel goes on by itself once it is allowed. macOS may quit and reopen the app; the panel then comes back by itself with step 4. Once you have been to System Settings, a quiet button reopens the app, for when it is on and nothing happens. From then on the app also tries whether it can hear your key, because macOS may still say no when it can.
4. **Try it.** You press your key, the panel shows your glossaries, and setup is done once you had about a second to see them. After a shorter press it says again how to try it. With ours you see the full list, so you can pick your topic. Its first line says where they are. If there are none yet, it says that they are still on their way, or that your agent is still making the first one. If the download failed, it says so here, with “Try Again”.

If you quit halfway, you go on at the same step, a download that was not done starts again, and what your agent made meanwhile still counts as new. × only closes the panel: a click on the menu bar icon brings the step back. Once done, the setup never comes back, also not after an update.

**The keyboard.** The panel only takes it in step 2, straight after you clicked something in it, and gives it back as soon as you have pressed your key or the panel closes. If you get to step 2 without a click, such as when glossaries appear in the folder you chose, a button asks you to click first. The app you were in stays in front. If you go to another app first, the panel stops waiting and shows a button to start again. It never takes the keyboard when the app starts by itself.

After setup, starting the app, or opening it again while it runs, shows for about three seconds that it is ready and which key to press. Then that dissolves. Pressing the key works during it too. If there are no glossaries to show, the message about that stays until you close it.

### 2. Dictate (almost all use)

1. Press your dictation key. The panel appears like a ghost on the glossary you had open last. The first time, it opens on the full list.
2. Glance, talk, keep working in other apps.
3. Press it again, or let go if you hold it. It disappears like a ghost too.

While it is open, the panel stays on top of every window. It starts small, in the top right corner of the screen, where people rarely read anything. It remembers where you drag it:

- **Solid** while you are only talking.
- **Ghost** once you move the mouse or click anywhere else: almost see-through. Only the terms are left (in the full list, the names of the glossaries), still just readable and in exactly the same place, each on a small patch of frosted glass that blurs the text behind it. A tiny nudge of the mouse does not count.
- **Solid again** when your mouse moves over it.

Drag an edge or a corner to make it your size. The edge lights up softly when you can take hold of it. The terms rearrange into as many columns as fit, and the app remembers it. “Back to Original Size” undoes that. It is in the menu you get with a right click on the menu bar icon, once you have a size of your own.

It also comes and goes like a ghost, and so does everything that changes inside it: see [How everything moves](#how-everything-moves).

How see-through and how fast are tuned by eye in the running app.

**What a glossary looks like:** every term with its explanation, without clicking. Terms are large and bold, explanations small and quiet, so the eye runs down the terms and reads an explanation only when unsure. The panel is wide rather than tall: terms sit in a grid, each in its own block, as many next to each other as fit. It starts at about 700 x 380 points on every screen, enough for the first eight terms or so; the rest is a scroll away, or make the panel bigger. The file's order is kept, row by row, because the most used terms come first.

**If dictation ends without the key,** the panel stays open. The key always switches the panel on or off, and a small × closes it, so one click puts it back in step.

### 3. Switch topic

Switching must take as few clicks as possible, and the app you are dictating to keeps focus.

- **One click:** the line at the top holds up to eight glossaries you used recently, with the open one marked. It fills itself. A new one comes first; one that is already there stays where it is, so nothing moves under your mouse. When there are more than fit, the open one moves to the middle, and you scroll the line itself, with two fingers sideways or a mouse wheel, to reach the rest. In a narrow panel it also comes back into view when you change the width, or after a message.
- **No click:** swipe sideways with two fingers anywhere below that line to move one along it. (With only a few names, on the line works too.) One swipe is one step, however far. The full list comes before the first.
- **Everything else:** the small grid icon in front opens the full list, grouped by area. Click a glossary to open it, or the icon again to go back to what you were reading. All names have the same size, and a long one takes two lines. In the narrowest panel, and with big text in a narrow one, the areas stand above their names.

The terms move along a little with your fingers, then they dissolve and the next glossary takes shape. In a ghost the line fades away. In the full list the names of the glossaries behave like terms: they stay in place, faded but still readable, while the areas fade away.

### 4. Find a glossary or a term

Click the magnifying glass at the top, type, pick. The names in the line make room for what you type, and results replace the terms with every letter. Until you type, you keep seeing what you were reading.

- **Best match first:** the whole name, then names that start with it, then a word that starts with it, then the middle of a word. Capitals, accents, hyphens and spaces do not matter. A plural also finds the singular, lower in the list. If nothing fits, one wrong letter is forgiven.
- Each result is one line: the name, its explanation, and on the right the glossary it is from (or the area, for a glossary). Where there is no room to read any of the explanation, it is left out.
- **Pick** with a click, or with the arrow keys and Return. The glossary opens with the term in view, marked for a moment.
- **Close** with Esc or the magnifying glass. You are back where you were.

After the setup, search is the only moment the panel takes the keyboard. Your own app stays in front, and gets the keyboard back as soon as you pick, close search, click in another app, go to another Space or dictate. So dictated text never lands in search. The panel stays solid while search is open.

### 5. Browse without dictating

Click the menu bar icon. The panel opens on the glossary you had open last, and stays until you close it: with ×, or with another click on the icon. If you start dictating while it is open, it hides when you stop.

It turns into a ghost like always when your mouse goes elsewhere. A click on the icon closes a ghost too.

A right click on the icon, or a click with Control, opens a short menu: "Add or Edit Your Glossaries…", "Back to Original Size" if you have a size of your own, "Settings…" and "Quit".

### 6. Make your own

You send a message to your own agent, such as Claude Code or Codex, and it makes the glossaries with you. The app writes that message for you, with your real folder in it.

- **No glossaries yet:** one click on "Make Your Own" copies the message. Only then, and only if there is no folder yet that you chose or the app made, the app makes a new one: `~/Glossaries`, or "Glossaries 2" if there is anything with that name. If you want ours after that, they go in the same folder.
- **You have some:** "Add or Edit Your Glossaries…", at the end of the full list and in the menu of the icon, opens a small sheet with one button, "Copy the Message".

Then the panel says that it is copied, what to do with it, and that you can close the panel in the meantime. A second copy shows too. Close it and open it again before there is anything, and it says it is waiting for your first glossary. If you do have glossaries, you get those back when you close it, click "Back" or start dictating, for example to answer your agent.

The agent asks one question at a time: which topics, and whether you have notes or a folder it may read. It leaves your notes as they are, asks before it changes a glossary you have, and says in the end what it made and what it was not sure about.

As soon as your agent has made the first one, the panel shows it by itself. If there are more at once, it shows the full list. There are three exceptions:

- **You closed the panel:** it stays closed, and the new glossary is there when you open it.
- **You are reading or dictating:** nothing changes under your eyes. The new one is only added to the names at the top.
- **You are still setting up:** the panel stays at the step you are at. The glossary is there when you try your key.

Agents often make several, some of them many minutes later. Every new one is added to the names at the top, but only the first opens by itself. That goes on until you copy the message again, choose another folder or quit the app. What you change in a glossary yourself is no news.

If your agent saved something the app cannot show, in the wrong place or written in another way, the panel says so after about ten seconds, and to ask your agent to check it. If you choose another folder after copying, it says that the message still names the old one, with "Copy Again".

New and changed files appear without a restart.

They do so within about two seconds, also while you read, search or dictate, and nothing jumps: the glossary you are reading stays where you scrolled to, search keeps what you typed, and the line at the top keeps its order. If the glossary you are reading is deleted, you land on the full list. If its file only gets another name, you stay in it. A file that is still being written shows once it is quiet for a second, also your very first; until then you keep seeing the good version. The same goes for a file that cannot be read for a while.

### 7. Get the latest glossaries

If you chose "Use ours", the app checks quietly once a day. When there is something new, a small note says so, such as "10 new glossaries", with a button to add them. The note is the first line of the full list, never over a glossary you are reading while you talk. It does not appear while you are looking at the list, but the next time you open it, so nothing moves under your mouse. "Get Latest Glossaries" in the settings does the same by hand, and says there what happened.

When you click:

- New glossaries are added.
- Ones you never touched are updated.
- Ones you changed, made read-only, or made yourself with the same name, stay as they are.
- Ones your agent makes in the same folder are yours, also when we have one with that name.
- Ones you deleted stay away. One you renamed is yours from then on.

Then the note says in one sentence what happened, such as "Added 10 glossaries, updated Typography, kept your own Evals and left out Databases, which you deleted." It is gone the next time you open the list. If some could not be saved, it still tells you what did work, names the ones that didn’t, and offers "Try Again".

If we drop a glossary, you keep yours. If we move one to another area, yours stays where it is and still gets updates.

For a folder the app did not make, there is no checking and no "Get Latest Glossaries". The settings say why: the folder is yours, and the app only reads it. The same goes for a copy of the folder it made: that is yours. In a git repo it only keeps the folder fresh that it made in that very place, so your home folder may be in git. You can move or rename the folder it made, or put back a backup of it; choose it again and it still knows.

### 8. When something is wrong

One sentence and one button each: folder missing, folder empty, a download that fails, permission missing. When there are no glossaries to show, "Use Our Glossaries" comes first, then "Make Your Own", and "Choose Folder…" is a quieter one below. If a folder you chose is missing, "Choose Folder…" comes first and "Use Our Glossaries" is the quieter one. If the permission is taken away while the app runs, it says so within a few seconds.

- **The permission stopped working,** such as after an update: the panel says that your key stopped working, not that you should set it up. In System Settings the switch may still be on. Then you remove the app from the list with − and add it again with +. A quiet button reopens the app, in case that is all it needs. It says this when it notices it and when the app starts. Close it, and a click on the menu bar icon shows your glossaries like always, because that needs no permission. The first line of the full list then leads back to the message. Once your key works, the panel says that it is ready, and goes, unless you are reading.
- **Folder missing** (moved, renamed, or on a disk that is not connected): choose the folder again. About a second after it is back, so are your glossaries, on the one you were reading. The app never makes another folder in its place, so "Make Your Own" is not there. If you click that in the setup while your folder is gone, you get this message, and the arrow at the top left takes you back to the step you were at. If you click "Use Our Glossaries", it says that you now see ours, and how to go back to your own folder.
- **Folder not allowed:** your Mac does not let the app open it. Choose it again.
- **Folder empty:** glossaries appear by themselves, or choose another folder.
- **A download that fails** (no internet, too slow, disk full): it says which, with "Try Again". A new folder is there completely or not at all, and no glossary is ever half written.
- **No room for a new folder** when you click "Make Your Own": it says so, with "Try Again".
- **Your home folder, or the whole disk:** the app does not accept these and says why, because too much changes in there.

## Settings

One small window, from the menu of the icon or the last line of the full list. Every change works at once; there is nothing to save. It is a normal window, so it takes the keyboard. When you close it, you are back in the app you came from. It opens next to the panel, so you can see both. On a small screen it may cover part of the panel, and if it does not fit, it scrolls.

- **Glossaries folder:** which one it is and how many glossaries are in it, "Show in Finder" and "Choose Folder…". Choosing a folder only reads it. "Get Latest Glossaries" is here too, if the app made the folder.
- **Dictation key:** click it and press the key you want. It counts when you let go. Esc or "Cancel" leaves it as it was. The panel does not react to any key meanwhile. If you go to another app meanwhile, it also stays as it was. A key you type with, such as K by itself, is refused. So are ⌘W, ⌘Q, and what macOS uses with ⌘ or an arrow, such as ⌘Space, because those take you somewhere else. And so are copy, cut, paste, undo and select all, because a dictation app may paste what you said while you choose. Below it: hold or press.
- **Text size:** small, normal, large or largest. The panel shows it straight away, and goes again with the settings if it was closed. Only your glossaries get bigger, not the line at the top or the messages. The blocks get wider too, so there may be fewer next to each other.
- **Shortcuts:** none until you choose one, the same way as the dictation key.
  - Show or hide your glossaries: the same as a click on the menu bar icon.
  - Search: also opens the panel if it is closed.
  - Previous and next glossary: along the line at the top. If the panel is closed, the first press opens it.
- **Open at login:** shows what macOS really does, also if you changed it in System Settings. If you switched it off there, only you can switch it on there, and there is a button that takes you to it.

A shortcut is refused, with the reason, if macOS uses it, if it is your dictation key or another shortcut, or if you need it in your apps: a key by itself, or with only one of ⌃, ⌥ and ⌘ (⇧ does not count), because ⌃C stops something in a terminal. So it takes two of them, or a function key by itself. The app cannot always tell that another app uses it. Then both do something, and you pick a different one.

## How the panel knows you are dictating

It listens for the key you chose in setup. It works with any dictation app and never asks which one you use.

## Look

Liquid Glass where macOS has it (26 and later). Older versions, back to macOS 14, get the standard macOS blur, with the same layout and behavior.

Quiet words, such as explanations and areas, all have the same grey. It has a contrast of at least 4.5 to 1 with the glass, over a white page and over dark code. For that, the glass is a little denser in dark mode.

## How everything moves

Like the ghost. Things take shape out of a soft blur, a little out of place, and dissolve back into it. Nothing pops, slides across or fades by itself.

- **One motion for everything:** the panel, search, results, the full list, another glossary, a term that changes, a message. Small changes inside the panel are quicker and lighter than the panel itself.
- **What belongs together goes together,** the scroll bar too.
- **It never makes you wait.** Words come first and can be read almost at once. Results change with every letter without any motion. Turning around halfway is smooth.
- **Reduce Motion** gives a plain fade.

Anything new in the panel moves this way too. The values are in one place, `Tuning.swift`.

## Changed from issue #1

- The panel turns into a ghost when you move the mouse or click elsewhere.
- Works on macOS versions without Liquid Glass.

- No built-in ⌥← / ⌥→: they move by word in every text field, and you may be typing while you talk.
- No built-in ⌥Space: other apps use it, and it types a special space.
- No Esc to hide: Esc belongs to the app you are working in.
- Setup offers our glossaries or your own, instead of assuming a clone.

## Open questions

- Name and personality. The ghost is a word we like for the fading; whether it belongs in the brand is decided in the branding step, and the first instinct is no.
