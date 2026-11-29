# MY SUCCULENT

MY SUCCULENT is a portrait-first Godot 4 game about caring for a small collection of expressive succulents. The project targets Android first and Windows x64 for desktop builds. The interface is Ukrainian; the in-game title stays in English.

## Current playable increment

This first foundation includes:

- A portrait home scene with a centered, animated plant and four care meters.
- Nine species with four growth stages and four idle frames per stage (128px frames).
- Water, play, rest, and tap reactions; gradual offline meter decay, sickness, death, and paid replanting.
- Multiple saved plants, species purchases, daily rewards, and a once-per-day care task.
- Versioned JSON saves under `user://`, a backup copy, and fallback when the primary save is invalid.
- A touch mini-game for catching falling drops, with a saved high score and a 20-leaf daily reward cap.
- Ukrainian collection, rewards, and settings screens, plus a responsive bottom navigation bar.
- GitHub Actions checks and Windows x64 / Android debug export jobs.

This is an early playable foundation, not the complete remake. Five more mini-games, legendary skins and evolutions, achievements, the full weather system, Android scheduled notifications, and broader animation states remain to be implemented. The CI job is the source of truth for whether imports, checks, and exports pass; no APK or Windows build is claimed until a run succeeds.

## Open and run

1. Install Godot 4.7.2 stable.
2. Open `project.godot` in the Godot editor and run the main scene.
3. On first launch, the game creates a local save. Care stats continue to decay while it is closed; this increment caps one offline calculation at 72 hours to make clock jumps less harsh.

## Checks and exports

The workflow downloads Godot 4.7.2 and export templates, imports the project headlessly, runs the game-rule and atlas checks, and creates downloadable Windows x64 and Android debug builds. Android export uses JDK 17 and the SDK packages listed in Godot 4.7's Android export documentation. Release signing keys are not stored in this public repository.

To run the logic checks locally:

```sh
godot --headless --path . --script res://tests/test_game_rules.gd
```

## Artwork source and rights

The nine pixel-art atlases were prepared from the individually separated and QA-reviewed species frames in the user-provided `MY_SUCCULENT_Codex_ReferencePack.zip` (`legacy/rust_macroquad_v0.3.3/assets/plants/plant_0.png` through `plant_8.png`). The archive contains no separate license file. Confirm and record the asset license before distributing the game outside this owner-managed repository. The approved sprite sheet was used as a style reference only; it is not loaded as a game atlas.

