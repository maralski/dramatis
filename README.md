# dramatis

**Every coding agent gets its own voice.** Run three agents, look away, and know from the sound of it that the sea captain in `checkout-api` has finished and the ship's computer in `web-shop` needs your permission.

> Early prototype. It works from the command line, and settings may still change.

- **All on your Mac.** The voices are made by [Ming-3.0-tts-0.5B](https://huggingface.co/inclusionAI/Ming-3.0-tts-0.5B) through [MingTTS](https://github.com/maralski/ming-tts), on the GPU. No account, no key, no Python.
- **Voices are descriptions.** Write "a dry, impeccably polite elderly English butler" in `troupe.json` and that is who speaks.
- **It says what happened**, not just that something did: the first sentence of the answer, and the question it ends with.
- **It doesn't slow the agent down.** The hook takes about 13 ms. Speech starts about 0.4 s later (M3 Max).
- Agents that wait for you speak first. Reports older than two minutes are dropped.

## Try it

You need a Mac with Apple silicon, Xcode 16 or later, and the voice model (3 GB, once).

```bash
hf download inclusionAI/Ming-3.0-tts-0.5B
```
```bash
git clone https://github.com/maralski/dramatis.git && cd dramatis
```
```bash
swift build -c release
```
```bash
.build/release/dramatis say --as butler "The tests pass, if one may say so."
```
```bash
.build/release/dramatis serve
```

`dramatis hooks` prints the settings for Claude Code and Codex. Projects get characters by themselves; change who plays what in `~/Library/Application Support/Dramatis/troupe.json`.

## Not done yet

- A menu bar app, so nothing has to run in a terminal.
- Freeze each character's voice: the same description can sound slightly different from line to line. Making one reference clip per character and cloning it would fix that.
- Speed: when the Mac is busy, speech is made slightly slower than it plays, so there can be gaps.
- Memory: the server holds about 3.8 GB, mostly weights mapped from the file.
- A signed and notarized download, and a Homebrew formula.

## License

Apache 2.0. The voice model is a separate download under its own license (MIT).
