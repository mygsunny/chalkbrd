<p align="center"><img src="docs/pictures/icon.png" width="128" alt="The icon: a gray chalk as the body of a butterfly"></p>

# chalkbrd

**A drawing board for the Mac that listens.** Say what you want to see, or scribble it with chalk, and an AI draws it on notepad paper, page by page. Tell a story, and it becomes a picture book that moves, talks and can be saved as a movie.

**[Download chalkbrd 2.13 for Mac (DMG)](https://github.com/mygsunny/chalkbrd/releases/download/v2.13/chalkbrd-2.13.dmg)** · [Release notes](https://github.com/mygsunny/chalkbrd/releases/tag/v2.13) · [How to install it](#install)

> **Alpha.** This is an experiment in what an AI can draw. Things change, and some do not work every time.

## What it can do

- **[Painted anime](#painted-anime)** that blinks, breathes and talks, also from a photo
- **[Draw by hand](#draw-by-hand)**: a scribble becomes a picture
- **[Ten art styles](#ten-art-styles)**, from clay and stained glass to pixel art and oil, and [nine pens](#nine-pen-styles)
- **[Draw by voice](#draw-by-voice)** in English or Chinese
- **[Whole stories](#tell-a-story)** with [characters that move and speak](#movement-and-voices-alpha), saved as a [movie](#movies-pdf-pictures-and-print)
- **[Turn, pose and copy](#move-turn-pose-and-copy)** everything on the page

## Contents

1. [Install](#install)
2. [Quick start](#quick-start)
3. [The demo page](#the-demo-page)
4. [Painted anime](#painted-anime)
5. [Draw by hand](#draw-by-hand)
6. [Ten art styles](#ten-art-styles)
7. [Nine pen styles](#nine-pen-styles)
8. [Draw by voice](#draw-by-voice)
9. [Change and delete with the eraser](#change-and-delete-with-the-eraser)
10. [Tell a story](#tell-a-story)
11. [Movement and voices (alpha)](#movement-and-voices-alpha)
12. [Photos](#photos)
13. [Pages](#pages)
14. [Six scenes on a page](#six-scenes-on-a-page)
15. [Move, turn, pose and copy](#move-turn-pose-and-copy)
16. [Layers](#layers)
17. [Library](#library)
18. [Movies, PDF, pictures and print](#movies-pdf-pictures-and-print)
19. [Settings](#settings)
20. [Keyboard shortcuts](#keyboard-shortcuts)
21. [What it needs](#what-it-needs)
22. [Privacy: what leaves your Mac](#privacy-what-leaves-your-mac)
23. [Build it yourself](#build-it-yourself)
24. [How the code is arranged](#how-the-code-is-arranged)

## Install

You need a Mac with Apple silicon and macOS 26 or later. More is under [What it needs](#what-it-needs).

1. **[Download the DMG](https://github.com/mygsunny/chalkbrd/releases/download/v2.13/chalkbrd-2.13.dmg)** and open it.
2. Drag **chalkbrd** onto **Applications**.
3. Open chalkbrd. The first time, macOS says that it could not verify the app. Click **Done**.
4. Go to **System Settings › Privacy & Security**, scroll down to the message about chalkbrd, click **Open Anyway** and confirm.

macOS asks this once, because the app is not signed with an Apple developer account and Apple has not checked it. If you would rather not do that, [build it yourself](#build-it-yourself).

## Quick start

1. [Install the app](#install) and open it.
2. Sign in with ChatGPT, or enter an OpenAI API key, in **Settings › Account & AI**.
3. Allow the microphone when macOS asks.
4. Hold <kbd>Control</kbd> + <kbd>Shift</kbd>, say **"a lighthouse on a cliff"**, and let go.

![The guide on an empty page: say it, draw it, or circle it with the eraser](docs/pictures/guide.jpg)

This guide is on every page that is still empty, so you never have to remember any of it. It is a drawing like any other: drag the dog, pull the kid's hand, turn the title. As soon as you talk, type or draw, the page is blank.

## The demo page

Page 2 of every new board is a page to play with: drag the cloud, pull the kid's hand, turn, flip and copy the dragon.

![The demo page: a kid in a yellow raincoat, a dog and a green dragon, with small notes on what to try](docs/pictures/demo.jpg)

It never gets in the way. Hold the talk keys and you have a blank page. With your first drawing the demo is gone, and it is never saved with your board. Boards in an art style or a painted look come without it.

## Painted anime

Three looks are painted by ChatGPT's own image tool instead of drawn: **Soft Light**, **Bright** and **Classic TV Anime**. Then the picture comes to life: the camera moves gently, hair stirs, everyone blinks, and whoever speaks moves their mouth.

![Left: a girl and her dog at a picnic by the sea, as painted anime. Right: the same scene in oil](docs/pictures/painted-and-oil.jpg)

*A girl and her dog have a picnic on a hill by the sea, in Soft Light and in oil.*

- **Without a photo:** choose a look in the palette and say what happens.
- **With a photo:** choose a look while the photo lies on the page. Everyone in it is painted anew, and new scenes follow with the same people. Use only photos of people who agree to it.
- **Any picture comes to life:** choose **Bring a Picture to Life** in the menu with the three dots, for example for a child's drawing. Its characters are drawn again as parts that can move, in the style of the picture.

These need the ChatGPT sign-in and are marked "caution, heavy usage". A picture takes about a minute or more.

## Draw by hand

While you hold <kbd>Control</kbd> + <kbd>Shift</kbd>, a chalk flies into your hand: the one you used last, or the blue one. More colors, a rainbow chalk and an eraser wait at the edge of the screen.

![Left: two stick figures, a car and a rainbow mark drawn with chalk. Right: what became of them](docs/pictures/draw-by-hand.jpg)

*Left: three quick scribbles. "They are best friends" for the two figures, nothing at all for the car, and "put a big green tree here" for the rainbow mark. Right: what became of them.*

- **Click a chalk** to change the color. Colors only tell things apart ("the yellow one is taller"); they do not decide the colors of the result.
- **The rainbow chalk** always makes something new in the place you marked.
- **Several things at once:** go on drawing while the AI works on the last one, up to four at a time.
- **Say something or say nothing.** A drawing without words is brought to life too.
- **Nothing drawn?** Then what you say is simply made new, whichever chalk you hold.

The switch above the bar decides how much of your drawing is kept:

| Mode | What it does |
|---|---|
| **As is** | Keeps the very shape you drew. A triangle stays a triangle, and an arm that is far too long stays that long. Without words, your chalk simply stays. |
| **Polish** (default) | Takes your drawing as inspiration. The triangle becomes a rounded one, the long arm stays longer than the other but believable. |
| **Generate** | Takes only the place. What you say is drawn there anew, in its right shape. |

![Top left: a chalk figure with one very long arm and a triangle for a ball. Top right: As is keeps both. Bottom left: Polish rounds the ball and shortens the arm. Bottom right: Generate draws a player with a round ball](docs/pictures/modes.jpg)

*Top left: the drawing, with the words "a kid playing basketball". Then As is, Polish and Generate.*

Every time you hold the keys, and for every color, you get a layer of its own. Your chalk drawing is kept too: a button in the [layers](#layers) shows it again.

**Deleting while you hold a chalk** only clears chalk drawings, never finished pictures: "delete this" clears the color in your hand, "delete the yellow one" clears yellow.

## Ten art styles

An art style is more than another pen. Each has a drawing language of its own: the AI builds its picture in another way, and the app paints it with another technique. So a board stays in the art style it was begun in, and choosing another one starts a new board.

![A little fox at sunset in nine art styles: paper cut-out, comic book, pixel art, ink brush, clay, stained glass, blueprint, anime and chibi](docs/pictures/art-styles.jpg)

*One scene, a little fox at sunset, in nine of them. From the top left: paper cut-out, comic book, pixel art, ink brush, clay, stained glass, blueprint, anime, chibi. The tenth is oil.*

Drawing by hand works in all of them except oil:

![Left: a stick figure in blue chalk on a sheet of clay. Right: it is made of clay, wears a red hat and stands beside a tree](docs/pictures/draw-in-clay.jpg)

*Scribble a friend, put a rainbow mark for "a big green tree", then circle him with the eraser and say "give him a red hat".*

The palette in the bar shows all styles; the nine pens are its first tile. **Oil** is marked "caution, heavy usage": it takes far more strokes, so it uses more of your plan and more time.

## Nine pen styles

One drawing, nine pens. Switch at any time with the palette in the bar; the drawing stays the same.

![The same picture in all nine pen styles](docs/pictures/nine-styles.jpg)

*In the order of this table, row by row.*

| | | |
|---|---|---|
| **Chalk** (default): the same chalks you draw with yourself, on paper | **Fine pen**: a fine pen and flat, pale colors | **Vibrant**: bright, full colors with clear lines |
| **Bold marker**: thick lines, like on a whiteboard | **Wobbly**: lines that are not quite straight | **Blackboard**: chalk on a well-wiped dark board |
| **Watercolor**: soft washes over light outlines | **Crayon**: waxy and grainy, like a child's | **Pencil**: graphite with a soft tone |

## Draw by voice

| You do | What happens |
|---|---|
| **Hold** <kbd>Control</kbd> + <kbd>Shift</kbd> and talk | It draws what you said when you let go. Works from any app. |
| **Tap** them once | The microphone stays open, and it draws while you talk. Tap again, or press <kbd>Esc</kbd>, when you are done. |
| **Type** in the bar at the bottom | The same without a microphone. The bar comes up when you move the mouse to the lower edge, or press <kbd>⌘K</kbd>. |

You can speak English or Chinese. What is drawn can be told to you in a short sentence, with captions below the page.

**One word is enough.** A small child who only says "banana" gets a banana. Then "tree", and there is a tree beside it. Each word adds that thing where it fits, and nothing else changes.

**Examples**

```text
banana
make the banana bigger
a lighthouse on a cliff at night
add a sun
make the sofa green
put the fox behind the tree
delete the tree
undo
```

It can also explain: labels, arrows, and bar charts or line graphs drawn to scale from the numbers you give.

```text
show how rain is made, with labels
a bar chart: 12 apples, 7 pears and 4 plums
```

What you ask for builds on what is already there: only the sofa turns green, and everything else stays as it was.

## Change and delete with the eraser

Take the eraser and move it around something. It leaves a blue trail.

- **Say nothing**, let go of the keys, and it is deleted.
- **Say what should happen**, and it is changed.

A rough circle is enough, also one that is not closed: when about 70 % of a thing is inside, all of it is meant.

![Left: the tree is circled with a blue trail. Right: it has become an apple tree](docs/pictures/eraser.jpg)

*Circle the tree and say "make it an apple tree". Nothing else on the page changes.*

```text
make it a dog
make it bigger
delete this
```

Rubbing to and fro only wipes chalk lines you drew yourself. **Undo** brings back whatever was deleted.

## Tell a story

There are two ways:

- **You tell it.** Tap the keys once and talk. It draws along, turns the pages by itself and takes the characters with it.
- **The AI tells it.** Ask for one. It thinks of all pages first, 16 at most, and draws them one after the other. <kbd>Esc</kbd> stops it.

```text
tell me a story about a fox who finds a boat, about two minutes long
```

![A story in twelve pages about a little mouse](docs/pictures/story-mouse.jpg)

**Read It to Me** in the menu with the three dots reads the board aloud.

## Movement and voices (alpha)

Say what the characters do, and they do it. Nothing is drawn again; the drawing itself moves.

![A fox walks across a meadow and hugs a bear](docs/pictures/hug.gif)

*"The fox walks to the bear and gives it a hug."*

```text
the sun goes down and the moon comes up
the boy is bouncing up and down
they all bring chairs, sit down and finish their food
```

- **Characters blink and talk.** Whoever speaks has a voice of their own, from deep to tiny, and their mouth moves with it.
- **Live background:** wind blows, trees sway, water flows and snow falls for as long as you look at the page.
- **Calm or lively:** calm (default) lets everyone glide softly. Lively moves arms and legs too, not always rightly.

**Animate Characters**, **Movement** and **Live Background** can be switched in the menu with the three dots, where **Play the Movement Again** is too.

## Photos

Drop a photo on the page, paste it, or use the picture button in the bar. You can move it and make it larger, and the AI draws after it and around it.

```text
draw a step-by-step guide on how to replace this outlet
```

![A guide in nine steps for replacing an outlet](docs/pictures/outlet-guide.jpg)

*An example of what it draws, not checked instructions. Ask an electrician before you work on wiring.*

## Pages

Move the mouse to the **left edge** and your pages slide in.

![The pages at the left edge](docs/pictures/pages.jpg)

Click a page to open it, drag it to another place, right-click it to duplicate or delete it, or press **+** for a new one.

At the bottom of the panel, **Title on the page** hides the title of the page you are drawing on. Thumbnails, movies and PDFs keep it.

## Six scenes on a page

Switch the page in the bar from one picture to a grid of six. Tell several scenes one after another, and each gets its place; a great moment takes two tiles or more.

![A fox wakes up, finds a red balloon and flies over the hills, in three scenes on one page](docs/pictures/six-scenes.jpg)

*"A fox wakes up in its den, then it finds a red balloon in the forest, then it flies over the hills with the balloon."*

## Move, turn, pose and copy

Click a thing on the page and a blue frame goes round it.

![Left: the kid is picked, with dots at hands, feet and head. Middle: the arm has been pulled down. Right: the kid as it was drawn in chalk](docs/pictures/pose.jpg)

*Left: picked. Middle: the hand pulled down. Right: the chalk drawing it was made from. The frame is shown at full strength here; it is fainter in the app until you change that.*

| Do this | To |
|---|---|
| **Drag** it from anywhere inside the frame | move it |
| **Pull the corner at the bottom right** | make it larger or smaller; words grow with it |
| **Drag the circle at the top right** | turn it; it rests at every 45°, counted from how it first stood |
| **Click the circle at the bottom left** | flip it |
| **Pull a dot** at a hand, foot, head, tail or wing | pose it |
| **Say "make this red"** | change only this |
| Press <kbd>Delete</kbd> | have the eraser wipe it off |

**Several at once:** drag a rectangle on the empty paper, or hold <kbd>Shift</kbd> and click. It is enough that the rectangle touches a thing.

**Copy, cut, paste, duplicate, select all and undo** work with the usual keys, with <kbd>Command</kbd> or <kbd>Control</kbd>, and with a right-click. Things can be pasted on another page too.

The frame is faint so that it does not cover the drawing. How strong it is, and whether it is drawn in the style of the board (chalk in Chalk, clay in Clay), is set in **Settings › Drawing**.

## Layers

Everything on a page is a thing of its own: the dog, the tree, the ground, a photo. Move the mouse to the **right edge** to see them all, the front one at the top.

![The layers at the right edge, with the kid picked](docs/pictures/layers.jpg)

- **Reorder:** drag a layer up or down to put it in front of or behind others.
- **Hide:** click the eye.
- **See your own drawing:** the button below the eye shows the chalk drawing a thing was made from, and the picture again. It is there for what you drew by hand.

## Library

All boards are saved by themselves. Arrange them by date, by topic or in folders of your own, and search them. Deleted boards go to a trash first.

![The library, arranged by date](docs/pictures/library.jpg)

## Movies, PDF, pictures and print

All of it is in the menu with the three dots and in the File menu.

| Format | What you get |
|---|---|
| **Movie** (MP4) | 480p, 720p or 1080p, as H.264 or the smaller HEVC. One page or the whole story, with the voice where it was read aloud. |
| **GIF** | One page, 480 dots wide, at most eight seconds. |
| **Living page** (HTML) | One file for any newer browser, in which the drawing itself moves. |
| **PDF** | The whole board. |
| **Picture** | The page you are looking at. |
| **Print** | On paper. |

A movie can have a **title and "The End"**, **subtitles**, and **soft music** that the app composes for the story.

## Settings

Press <kbd>Command</kbd> + <kbd>,</kbd>. There is a search field for all of it.

| Page | What you can set |
|---|---|
| **Account & AI** | ChatGPT sign-in or OpenAI API key, usage, the model, how long it thinks, speed |
| **Talking** | the keys and how they work, the microphone, who writes down what you say, when it begins to draw in a story |
| **Voice** | ChatGPT's voice or the Mac's, its speed, when it speaks, captions and their size |
| **Drawing** | style and paper of new boards, movement, wobble, chalk specks, handwriting for English and Chinese, how large the names of things are, how strong the frame around a picked thing is and how it is drawn, the page title |
| **Chalk** | what becomes of your drawing, where the chalks wait, how they are fanned out, lightning, glow, the look of the chalk that draws |
| **Library** | where boards are kept, whether photos are sent |

## Keyboard shortcuts

| Drawing | | Pages and layers | |
|---|---|---|---|
| Talk or draw | hold <kbd>⌃⇧</kbd> | New page | <kbd>⇧⌘N</kbd> |
| Open the microphone | tap <kbd>⌃⇧</kbd> | Copy, cut, paste | <kbd>⌘C</kbd> <kbd>⌘X</kbd> <kbd>⌘V</kbd> |
| Type what to draw | <kbd>⌘K</kbd> | Next or previous page | <kbd>⌘→</kbd> <kbd>⌘←</kbd> |
| Stop drawing | <kbd>⌘.</kbd> | Show pages | <kbd>⌃⌘S</kbd> |
| Undo, redo | <kbd>⌘Z</kbd> <kbd>⇧⌘Z</kbd> | Show layers | <kbd>⌃⌘L</kbd> |
| Put a photo on the page | <kbd>⌘I</kbd> | Bring forward, send backward | <kbd>⌘]</kbd> <kbd>⌘[</kbd> |
| Read it to me | <kbd>⌘R</kbd> | To the front, to the back | <kbd>⇧⌘]</kbd> <kbd>⇧⌘[</kbd> |
| Settings | <kbd>⌘,</kbd> | Duplicate, select all | <kbd>⌘D</kbd> <kbd>⌘A</kbd> |

| Boards and files | |
|---|---|
| New board | <kbd>⌘N</kbd> |
| Library | <kbd>⌘L</kbd> |
| Save as a movie, GIF or living page | <kbd>⇧⌘M</kbd> |
| Save as PDF | <kbd>⌘S</kbd> |
| Save this page as a picture | <kbd>⇧⌘S</kbd> |
| Print | <kbd>⌘P</kbd> |
| Show or hide the board from any app | <kbd>⌃⌥⌘B</kbd> |

The talk keys and the last one can be changed in Settings › Talking.

## What it needs

- A Mac with Apple silicon and **macOS 26**
- One of these:
  - **ChatGPT sign-in:** the ChatGPT app for Mac, or Codex. Drawing uses your plan's Codex usage.
  - **OpenAI API key:** entered in the settings and kept in the Keychain. OpenAI bills you for each use. The key is never used unless you choose it, also not when your plan is used up.

OpenAI does not permit the ChatGPT sign-in of Codex for commercial or hosted services built on it: with it, this is an app for your own use.

## Privacy: what leaves your Mac

| What | Where it goes |
|---|---|
| What you say or type, and what is on the board | To OpenAI with each request |
| What you draw or circle | To OpenAI, with a picture of that place |
| The sound of your voice | To OpenAI to be written down. With **This Mac** in Settings › Talking it is not; macOS may then use Apple's service for a language it does not have on the Mac. |
| Photos | To OpenAI with what you ask about them. Can be switched off. |
| Sentences read aloud | To OpenAI with ChatGPT's voice; not with the Mac's voice |

The microphone only listens while you hold the keys, or between two taps. Boards are kept in `~/Library/Application Support/chalkbrd` or in a folder you choose.

## Build it yourself

You need Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
cd app
xcodegen generate
open chalkbrd.xcodeproj
```

Then press **Run**. If Xcode asks for a team, choose your own under *Signing & Capabilities*.

**Tests**, from the top folder:

```bash
scripts/test.sh
```

```bash
cd app/ProviderKit && swift test
```

**A DMG** to pass on, in `build/dmg`:

```bash
scripts/dmg.sh
```

If macOS asks whether the tests may read your Documents folder, allow it, or keep the project somewhere else.

**A silent test copy** with its own settings and boards (after a debug build with `-derivedDataPath build`), which takes orders from the command line:

```bash
scripts/live/go.sh /tmp/try
```

```bash
scripts/live/send.sh /tmp/try "ask draw a cat"
```

## How the code is arranged

It is written in Swift 6 with SwiftUI and SpriteKit, without third-party packages.

| Folder | What is in it |
|---|---|
| `app/chalkbrd/App` | the app itself: window, menus, keys, microphone, and `BoardCenter`, which sends requests and lays answers on the page |
| `app/chalkbrd/Core` | boards, pages and layers, what the AI is told (`BoardPrompt`) and how its answer is checked (`Reply`), movement, music, voices |
| `app/chalkbrd/UI` | everything that is seen: the page, the chalk and its tray, the bar, the library, settings, movies |
| `app/chalkbrd/Art` | the art styles, each in a file of its own: what the AI is told and how it is painted |
| `app/chalkbrd/Tests` | the tests |
| `app/ProviderKit` | the connection to Codex and to the OpenAI API, a package of its own |

The AI never sends code that is run: it sends lines and shapes as data, which are checked before they are drawn.

More about [the art styles](docs/arts.md), [drawing by hand](docs/hand.md), [speech to text](docs/dictation.md) and [movies](docs/movies.md).

Third-party notices are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
