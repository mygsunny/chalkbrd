# Drawing by hand

- **Tray** (`UI/Tray.swift`): with the talk keys held (or tapped, or held once with `talkStays`) nine chalks, the eraser and the rainbow chalk fly to the edge of the screen: right, in the middle; other edges, vertical or horizontal, fanned out 0 to 180 degrees, dragged anywhere. A quarter larger than the usual chalk, two flashes of the spin's lightning on arrival, tips that glow and pulse. A click takes another one.
- **Colours only tell things apart**, never the colour of the result. The rainbow always generates.
- **There is no bare pointer**: the blue chalk flies into the hand at once. Whoever only talks asks for anything, "add a sun", "delete the tree"; once something was drawn with it, or another chalk was taken, words are about the drawing (`Hand.isGiven`).
- **Circling** is the eraser's: moved round something it leaves the blue trail (`HandShape.ring`), no box, for a change as well as to delete.
- **Modes** (`HandMode`): as it is, polish (default, the drawing is the reference), generate. Also when nothing is said.
- **Taking away**: what is in the hand decides. Only said, or circled or rubbed over with the eraser, finished things go. With a chalk in the hand they never do: "delete this", "delete the tree" or "start over" then clears the chalk drawing of that colour, or of the colour that is named, without the AI (`Spot.chalk`, `BoardCenter.clearInk`).
- **Eraser**: by itself it wipes only lines drawn by hand. Seen from above; the felt shows opposite to the way it moves.
- **Jobs** (`BoardCenter`, "By hand"): each thing pointed at or drawn is a request of its own, up to 4 at once, beside the normal answer. Those that touch the same place wait. An answer lands only as whole steps and never in the middle of another one's step. Step numbers stay with the answer that gave them (`Reply.placed`), and Undo knows whose step is whose (`owners`).
- **Rainbow light** at the window's edge while the first thing is said for an empty page (`Glow`).

Measured on 2026-12-29 with GPT-6.3 Astra, medium: two to three things at once 14 to 17 s until all are drawn and told; growing a tree 3.6 s; "remove this" at once, without the AI.

Open: a tree grows only as large as the page has room for.
