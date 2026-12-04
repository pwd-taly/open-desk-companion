# Open Desk Companion

This is an Apache-2.0 derivative of Nūs Companion. Preserve the attribution in
`NOTICE`, the license text, and changed-file notices.

Use Node.js 22 on Apple Silicon. Provision the pinned local speech engine with
`bash scripts/setup-mac-voice.sh`. Package with `npm run dist:companion:mac`.

The macOS build excludes the upstream Publik integration and uses local
speech transcription. Keep upstream account, feedback, and telemetry services
disconnected. Use a separate application profile and bundle identifier.
