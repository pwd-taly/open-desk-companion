# Open Desk Companion

Ask about your screen by voice or text on an Apple Silicon Mac. Use your own AI provider key in **Settings → Keys**, or use Claude Code after installing and signing in to it separately.

For Gemini, save an API key in the Gemini row. Google manages eligible credits and usage on the project associated with that key. [Google AI Studio API keys](https://aistudio.google.com/apikey)

## Privacy

Open Desk Companion uses your selected AI provider or Claude Code. Any screenshot, document, or other attachment included in a request goes to that service along with your prompt. The build uses local Whisper for speech recognition and macOS voices for spoken replies. It opens directly to the dashboard. A Publik account is unnecessary, and the fork disables upstream accounts, feedback uploads, and usage reporting. Camera, microphone, and screen permissions remain subject to macOS controls.

## Build for Apple Silicon

On an Apple Silicon Mac, install Node.js 22, the Xcode Command Line Tools, and CMake. Run these commands from the project directory.

```sh
npm ci
bash scripts/setup-mac-voice.sh
npm run dist:companion:mac -- --dir
```

The voice setup builds a pinned whisper.cpp release, downloads the pinned English model, checks the files, and runs a local transcription test. The unpacked app is in `dist-companion/mac-arm64/`. On a Mac with access to Disk Images services, omit `-- --dir` to also create a DMG. The app is ad-hoc signed and unnotarized.

## License and attribution

The project is licensed under Apache-2.0 and derives from Nūs Companion by Pranav Desu and contributors, tag `v0.1.41`, commit `fffabfbd44f6e57bf80b2425c015617bcbe1074a`. [Upstream source](https://github.com/potlakai/nus-companion/tree/fffabfbd44f6e57bf80b2425c015617bcbe1074a)

See [LICENSE](LICENSE), [NOTICE](NOTICE), and [THIRD-PARTY.md](THIRD-PARTY.md) for the license and third-party attributions.
