# Speech to text by ChatGPT

- **How.** GPT-6.3 Astra takes recordings in an ordinary request of the Codex app-server (`{"type":"audio","url":"data:audio/wav;base64,…"}`), with the ChatGPT sign-in. `ProviderModel.hears` says which models can. The realtime connection by websocket asks for a paid API key and is not used.
- **Cut in the pauses** (`SoundCutter`): 0.95 s while the keys are held, 0.7 s in a story. In one long recording with silences the model left out all that came after the first one. Pieces go at the same time and are joined in their order. The loudest input is taken, a quiet voice is made louder.
- **Words that may come up** go along: the names of what is on the board, and what was said just before.
- **When it fails or takes over 15 s** the recogniser of the Mac writes that piece down. Settings, Talking: ChatGPT or this Mac.
- **Measured** on 8 sentences by synthetic voices with accents, noise and quiet (Chinese, Korean, Japanese, Indian, German, Irish, American), 127 words: ChatGPT 3 wrong (2 %), the Mac 56 (44 %). 2.8 to 4.5 s after the end, about 3,700 tokens each. No recording of a real person was tried.
