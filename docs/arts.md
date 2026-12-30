# The art styles

The nine pen styles show one drawing with nine pens. An **art** is something else, a drawing language of its own: the AI is told to build its picture in another way, the strokes carry other things (any colour, a second one, a manner, a size), and the app paints them in another way. Somebody who sees only a corner of a page should know which art it is. A board keeps the art it was begun in.

Everything about one art is in `app/chalkbrd/Art/<Name>Art.swift`: `guide` (what the AI is told) and the painting (`ground`, `paint`, `finish`, `plate`, `letters`, `words`, `hand`). The protocol, with what each part is for, is in `Core/Art.swift`. How the guide is put into the instructions and the form of the answer is in `Core/BoardPrompt.swift`.

## A picture comes to life

`App/PictureReader.swift` and `Core/Likeness.swift` read a picture in four steps: the whole (style, who is there, who holds what), every part by itself, one comparison with the original, and a last look at the whole page. The result is drawn with `Art/PictureArt.swift`, which takes on the style of that picture.

## Painted looks

1. The photo, or somebody invented, is painted by ChatGPT's image tool (`App/Painter.swift`). It runs in a Codex process of its own in which no other tool is allowed. That picture is the model for all others.
2. A wish becomes 1 to 8 scenes, each one calm moment.
3. For each picture two more are painted: the place without the people, and everyone with closed eyes and an open mouth.
4. The Mac cuts the people out (`App/Cutter.swift`) and lays only the changed eyes and mouths over the faces.
5. The stage (`UI/PaintedStage.swift`) moves only what can be moved rightly: camera, breath, hair, blinking, the mouth while speaking, petals, leaves, snow, rain or dust.

Places and figures that were painted once are used again (`Core/Stock.swift`, `App/Joiner.swift`).

Movement is calm by default. New poses have to be painted, and a face far away stays still.

## Grain

Specks of chalk, wax, graphite and water belong to each stroke (`Grain.specks`, `Inked`), never to a layer over the page, or they would stand still while things move.
