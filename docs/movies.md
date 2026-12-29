# Movies

- **MP4 with H.264** is what is offered first: HEVC is about a third smaller and as sharp, but does not play on every Windows PC and older Android phone. MOV is only another wrapping and as large.
- **GIF**: large for what it shows, but it repeats by itself in chats. Pictures that are the same as the one before are kept as one for longer.
- **Living page** (`UI/LivingPage.swift`): parts, places and a small player in one file, nothing from the net. All that moves by itself fits into one round of 8 pi seconds (`Alive.round`), so it goes on for ever without a jump. A longer film hardly makes it larger. AVIF needs a browser from about 2023 on. In a chat it is a file to open.
- Not used: SWF (no browser plays it since 2020), Lottie and Rive (made for simple vector shapes, and both need a player of their own).
- The voice is taken from what was spoken in the app. A story that was never read aloud makes a silent movie.
- `Camera` renders without a window through `SKRenderer`.

## Title, end, subtitles, music

All in `UI/MovieExtras.swift` and `Core/Music.swift`; switched in the form, none of them for a GIF.

- **Title** (2.6 s) and **The End** (2.4 s, 完 when the title is Chinese): the first or the last page out of focus and darker (paler on light paper), with the words in the handwriting of the board. It runs over into the page itself, which seems to come into focus. Only for a whole story, not for one page of many.
- **Subtitles**: at most two lines of 440 points; a longer sentence is cut near its middle, at a comma if there is one, and changes at the quietest moment of the voice near there. A story that was never read aloud is shown for as long as one needs to read it. In a living page the texts are always there; CC, or the key C, shows them, and the switch in the form says whether they are shown at first.
- **Music**: composed for each board from its number, always the same for the same board. One scale for the whole story (B flat, C, D, E flat or F major; a storm is around its sixth note, so natural minor), three thoughts of nine steps that all moods share, parts in the order A A B A C B A C of eight bars: a thought, the same over other chords, once more from another place, an answer. What comes back is varied, and a bar is hardly ever the same as one of the six before it. Calm 76 beats a minute, playful 106, night 62, storm 92. The mood is that of the page: words of a storm; night paper, a film that gets dark or words of the night; words or deeds that are lively; else calm. It changes with the bar, so there is no gap.
- **Its sound**: a music box (partials 1, 2, 3 and a little 5.4, each dying away on its own), a pad of two slightly different sines, a soft bass, a small room. For a story of twelve scenes: a tune between G3 and G6 (in 400 boards), half of the energy below 500 Hz, -27 dB from 2 to 4 kHz and -46 dB above; no step between two samples is larger than 0.07 of full scale. In the movie the voice is at -19 dB, the music alone at -28 dB and under the voice at -38 dB. It goes down in 0.35 s before a word and comes back in 0.9 s. Nobody has listened to it yet: this was judged by numbers.
- In a living page the music is one track that the player makes softer; on an iPhone a page may not change the loudness, so there it stays as loud as it is.
