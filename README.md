# Infinity World • Godot edition

## Playing

On a Mac (Apple Silicon), open Infinity World.dmg and drag the app to Applications. On Windows x64, run InfinityWorld-Setup.exe. The game starts its own local DM server, so just open it like any other app. If the Mac build isn't signed with a Developer ID, the first launch asks for permission: open System Settings → Privacy & Security and choose Open Anyway.

Quick Start enters the crypt with no API key. For an AI campaign, open Settings → AI & API Key, select a Dungeon Master, paste the matching API key and save. Choose Forge Hero and enter a premise. You can switch providers between turns.

* Google Gemini — https://aistudio.google.com/apikey
* OpenAI — https://platform.openai.com/api-keys
* Anthropic Claude — https://platform.claude.com/

Chat subscriptions and API usage have separate billing. The selected provider receives the campaign context and prompts. New keys are kept in memory by default. If Remember is checked, keys are stored as plain text in the local Godot user data folder (iw_settings.cfg), outside saved adventures. Uncheck Remember and save to remove all stored keys. Clear the fields too to remove keys from the current session. The server can also use environment keys GEMINI_API_KEY, OPENAI_API_KEY and ANTHROPIC_API_KEY. The DM uses model tiers: a fast model for chatter outside combat (Gemini Flash-Lite, Claude Haiku, GPT-5 nano), the usual model for ordinary turns, and the strongest one for the campaign backstory, new scenes and travel (Gemini Pro, Claude Opus, GPT-5), falling back to the usual model when it's out of quota. Override them with GEMINI_MODEL_FAST/GEMINI_MODEL_DEEP, ANTHROPIC_MODEL_FAST/ANTHROPIC_MODEL/ANTHROPIC_MODEL_DEEP and OPENAI_MODEL_FAST/OPENAI_MODEL/OPENAI_MODEL_DEEP, or set IW_MODEL_TIERS=off to use one model for everything. Voice uses Gemini or local Kokoro, which may download weights on first use.

Use WASD to pan, Q/E to rotate, Space to follow, Tab to cycle heroes, C for the sheet, I for inventory, J for the journal, and M for the atlas. Right-click for interactions. Choose a spell then a target or tile. Enter freeform actions in the Chronicle. Try “I roll an Arcana check” or describe an unexpected choice. Each campaign keeps its own autosaves: starting a new one keeps the last one's latest autosave under Saved Adventures, so you can go back to it.

## Development

Use Node 22+ and Godot 4.8 stable. Run npm ci then node launch.mjs. The loopback server defaults to port 8791. IW_SERVER_PORT overrides the port for both processes.

Run npm run typecheck for shared and server code, npm test for the Godot integration and shared rules suites, and node launch.mjs -- --iw-autotest for the visual walkthrough. The latter uses a separate temporary slot and skips live DM and voice requests. The archived npm run test:legacy suite includes web renderer checks that require the original web repository.

Run npm run build on macOS with the matching macOS and Windows Godot export templates installed, and makensis for the Windows installer (brew install makensis). The build verifies the portable Node downloads, installs the locked runtime dependencies and produces dist/Infinity World.dmg (the DM server is packed inside the app) and dist/InfinityWorld-Setup.exe, plus the unpacked builds in dist/macOS and dist/Windows. No private .env is copied into the packages.

Signing: by default the Mac app is ad-hoc signed. Set IW_SIGN_IDENTITY to a "Developer ID Application: …" identity to sign it with hardened runtime, and IW_NOTARY_PROFILE to a notarytool keychain profile (xcrun notarytool store-credentials) to notarize and staple the .dmg as well. The Windows installer is unsigned, so SmartScreen shows "More info → Run anyway" until it's signed with a code-signing certificate.
