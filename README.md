# NitroCode AI

Arabic (RTL) AI chat app for programmers, built with Flutter. Tabs: Artifacts (code blocks from your chats), Code (code mode), Projects (custom instructions), Chat. "Add to session" sheet, model picker, copyable code cards.

No API keys are in the app or this repo. The app talks to a small Cloudflare Worker (`worker/worker.js`) that holds the model keys as secrets and tries free models in turn.

APK: built by GitHub Actions on every push to main, attached to a release.
