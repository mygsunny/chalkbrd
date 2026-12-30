# Drawing by hand

- **Tray** (`UI/Tray.swift`): with the talk keys held (or tapped, or held once with `talkStays`) nine chalks, the eraser and the rainbow chalk fly to the edge of the screen: right, in the middle; other edges, vertical or horizontal, fanned out 0 to 180 degrees, dragged anywhere. A quarter larger than the usual chalk, two flashes of the spin's lightning on arrival, tips that glow and pulse. A click takes another one. Not in the painted looks and oil (`DrawingStyle.takesHand`): they cost too much, and are only asked for in words.
- **Colours only tell things apart**, never the colour of the result. The rainbow always generates.
- **There is no bare pointer**: a chalk flies into the hand at once, the one that was used last (`lastInk`), after the eraser the blue one. Whoever only talks asks for anything, "add a sun", "delete the tree"; once something was drawn with it, or another chalk was taken, words are about the drawing (`Hand.isGiven`).
- **Circling** is the eraser's: moved round something it leaves the blue trail (`HandShape.ring`), no box, for a change as well as to delete.
- **Modes** (`HandMode`, `HandPrompt`): as is keeps the very shape, and stays chalk when nothing is said. Polish (default) takes it as inspiration: the AI hears it roughly (`HandLine.sketch`: a closed shape in a box, a line by a few points) and not every point, which it would trace. Generate takes only the place (`Spot.isPlace`): the AI gets no point of the lines and does not see them, as soon as the words say what it is (`HandShape.saysWhat`). The rainbow does the same.
- **Layers of their own**: every press of the keys, and every color of it (`HandLine.sheet`, `LayerID.ink`). What was made of a drawing keeps its chalk (`Step.drawn`), and the button under the eye shows it (`BoardPage.asDrawn`).
- **Taking away**: what is in the hand decides. Only said, or circled or rubbed over with the eraser, finished things go. With a chalk in the hand they never do: "delete this", "delete the tree" or "start over" then clears the chalk drawing of that colour, or of the colour that is named, without the AI (`Spot.chalk`, `BoardCenter.clearInk`).
- **Circled in silence** a thing goes as well (`wipeCircled`): when the keys are let go, or after 4 s with an open microphone. Other words change it. 70 % of what is seen of a thing is enough, with a margin of 32 points (`HandShape.reach`), and so is most of the way round (`openRing`).
- **What is taken away** is kept with the page (`BoardPage.gone`), not among the strokes, so that it goes at once and no answer puts it back.
- **Eraser**: rubbed to and fro it wipes only lines drawn by hand. Seen from above; the felt shows opposite to the way it moves.
- **Jobs** (`BoardCenter`, "By hand"): each thing pointed at or drawn is a request of its own, up to 4 at once, beside the normal answer. Those that touch the same place wait. An answer lands only as whole steps and never in the middle of another one's step. Step numbers stay with the answer that gave them (`Reply.placed`), and Undo knows whose step is whose (`owners`).
- **Rainbow light** at the window's edge while the first thing is said for an empty page (`Glow`).
- **In an art** what is drawn becomes just that thing (`HandPrompt.alone`): no background, names or magnified details, which would cover what is drawn at the same moment. On the dark pages of pixel art, stained glass and blueprint the chalk is bright (`DrawingStyle.ground`).
- **Words alone**, with any chalk, are an ordinary request. The bare name of a thing is one more thing on the open page.
- **Taken hold of** is a thing anywhere inside its border (`BoardPage.thing(at:)`, `handle(at:)`).

Measured on 2026-12-29 with GPT-6.3 Astra, medium: two to three things at once 14 to 17 s until all are drawn and told; growing a tree 3.6 s; "remove this" at once, without the AI.
- **Turn, flip, size** (`Core/Turn.swift`): lines are turned point by point; words, boxes with words and `Repeat` keep their shape and carry `PadItem.turn`. Words are never mirrored. A turn rests at every eighth, counted from how the thing first stood (`BoardPage.tilts`).
- **Posing** (`Core/Joints.swift`): a limb turns at its joint, and what belongs to it goes along. Head and face are always one.
- **Several at once** (`Core/Several.swift`): the rectangle takes what it touches by 7 % of what is drawn (`BoardPage.touched`).
- **Copy and paste** (`Core/Clip.swift`): `PadItem.isApart` marks copies, so that a second sign or chart does not wipe the first.
- **Frame and handles** (`UI/LayerHandles.swift`): 35 % at first (`Preferences.handleStrength`), or drawn by the art itself (`StyledHandle`).
- **The demo page** (`Core/Demo.swift`, `Resources/Guide/demo.json`): page 2 of a board with nothing of its own. It is never saved, exported or told to the AI.
- **The guide on an empty page** (`Core/GuidePage.swift`, `BoardCenter.fillGuide`) is made of things like all others, in the style of the board. `BoardPage.guide` says which instructions these are; such a page still counts as empty, is `bare` for the file, the AI, PDF and movies, and is blank with the first thing that is said, typed, drawn or pasted.
- **The keys in the guide** are not things: `GuideLook.row` places them, `GuideKeys` draws them the same in every style, and nobody can move or delete them.
- **Size** (`PadItem.size`): how large words are written and how fine lines are drawn. In an art, small things are painted large and made smaller.
- **The bar** comes up in the lowest 4 % of the window (`BoardView.edge`).

Open: a tree grows only as large as the page has room for.
