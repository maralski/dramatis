# dramatis

**Every coding agent gets its own voice.** Run three agents, look away, and know from the sound of it that the sea captain in `checkout-api` has finished and the ship's computer in `web-shop` needs your permission.

> Early version. Settings may still change.

- **All on your Mac.** The voices are made by [Ming-3.0-tts-0.5B](https://huggingface.co/inclusionAI/Ming-3.0-tts-0.5B) through [MingTTS](https://github.com/maralski/ming-tts), on the GPU. No account, no key, no Python.
- **Voices are descriptions.** Write "An old man with a deep, rough, gravelly voice, speaking slowly and gruffly" in `troupe.json` and that is who speaks. Say how old, how high, what texture and how fast: "a sea captain" on its own can come out as anyone.
- **A voice stays the same.** Each character is recorded once, from its description, and every line copies that recording. Of three takes, the one least like the other characters is kept.
- **It says what happened**, not just that something did: the first sentence of the answer, and the question it ends with.
- **It doesn't slow the agent down.** The hook takes about 13 ms. Speech starts about 0.4 s later (M3 Max).
- Agents that wait for you speak first. Reports older than two minutes are dropped.

## Try it

You need a Mac with Apple silicon, macOS 14 or later, and the voice model (3 GB, once).

```bash
brew install hf && hf download inclusionAI/Ming-3.0-tts-0.5B
```

**In the menu bar.** Download the `.dmg` from the [latest release](https://github.com/maralski/dramatis/releases/latest), open it, drag Dramatis onto Applications and start it from there. The menu connects your agents, pauses the voices, repeats a line, and lets you choose who plays what.

**In a terminal.**

```bash
brew install maralski/tap/dramatis
```
```bash
dramatis say --as butler "The tests pass, if one may say so."
```
```bash
dramatis serve
```

`dramatis hooks` prints the settings for Claude Code and Codex.

The first start records the eight voices, which takes about a minute on an M3 Max, or two if other programs keep the GPU busy. Projects get characters by themselves; change them in the menu or in `~/Library/Application Support/Dramatis/troupe.json`. For another take on a character, change its description.

## What it needs

- **Memory:** about 2 GB while it speaks, and about 50 MB from a minute after the last line. The next line then starts about a second later, because the model has to load. Recording voices takes 3.3 GB while it lasts.
- **Speed:** an M3 Max makes a second of speech in 0.2 seconds, and in 0.6 with three other models on the GPU. If your Mac is slower than that, a line starts later instead of having gaps.

To build it yourself, with Xcode 16 or later: `swift build -c release`. The program is then `.build/release/dramatis`. `scripts/build-release.sh` also makes the app.

## License

Apache 2.0. The voice model is a separate download under its own license (MIT).
