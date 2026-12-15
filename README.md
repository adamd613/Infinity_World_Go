# Infinity World (Godot 4 Edition)

A Baldur's Gate-inspired dark fantasy tactical RPG powered by an AI Dungeon Master (Gemini free tier / OpenAI), free local neural narration (`Kokoro-82M`), and **Godot 4.8 Forward+**.

## Quick Start (Mac & Windows)
1. Install **Node.js 20+** and **Godot 4.8+** (`brew install --cask godot` on macOS).
2. Double-click `Launch_Infinity_World.command` (macOS) or `Launch_Infinity_World.bat` (Windows).
3. Enter your free Google Gemini API key from [Google AI Studio](https://aistudio.google.com/app/apikey) in the landing menu (or test locally in **Quick Start: Sunken Crypt**).

## Architecture
- `shared/` + `server/`: Authoritative D&D-inspired rules, AI DM orchestrator, grid tactical pathing, and local Kokoro TTS server on `http://localhost:8787`.
- `godot_project/`: Native Godot 4 Forward+ 3D game client (`TacticalCamera`, `SceneBuilder`, `UnitController`, `GameBridge`, `AudioManager`).
- `tools/`: Blender `.glb` auto-rigger & Quaternius motion retargeter (`tools/rig_and_animate_godot_assets.py`).
