# OUTLIERS — Portfolio Prototype Shell (SP-05)

Godot 4.x shell for the Newtown mission: menu → squad select (3 of 11) →
story briefing → three levels → results. Built on the Newtown combat
slice (data-driven kits, isometric-feel movement, destructibles) and the
Kika sprite pilot (real atlas for Kika).

Branch: `integration` (rri-rp/Outliers). Shared base, file
ownership, interfaces, and PR rules: see `INTEGRATION.md`.

## Run

```bash
godot --path .            # windowed
godot --headless --path . # headless
```

Web export (SP-09): Godot 4.7.2, GL Compatibility, viewport 960×600.

## Test

```bash
GODOT_BIN=/path/to/Godot_v4.7.2-stable_linux.x86_64 bash qa/run.sh
```

Headless smoke tests: boots to menu, drives the full flow with simulated
keys (difficulty, select, briefings, real J-attack combat, L1→L2→L3,
boss, extraction, win), checks Hard scaling, the boss randomizer, pause,
and Tab control switching; then the integration smoke validates the
shared contracts (all 11 profiles, action phases, squad/boss rules,
mission events). Exits 0 only if every case passes.

## Controls

- WASD / Arrows — move
- Shift — dash (2s cooldown)
- J — basic attack
- Space — signature ability
- Tab — switch the fighter you drive (squad of 3)
- 1 / 2 / 3 — difficulty on the menu (Easy / Normal / Hard)
- Enter — advance screens
- Esc — pause
- R — rebuild the L1 crate / run again on results

## The mission

- **L1 Elimination:** defeat 10. Fighters respawn on a delay, never two
  of the same at once, two live at a time (five on the floor with the
  squad of 3).
- **L2 Breach:** destroy three shielded conduits while the floor fights
  back. Objectives do not rebuild; enemies do.
- **L3 Boss:** one Apex — Fuse or Protocol Siege, picked at random at
  run start. Beat the boss, reach extraction, run over.

## Files

- `scripts/main.gd` — Game Director: arena, screen flow, mission wiring.
- `scripts/events.gd` — objective state machine (L1/L2/L3).
- `scripts/respawn.gd` — pool manager (delay, no duplicates, floor cap).
- `scripts/roster.gd` — RESPARK ELEVEN roster + kit loading.
- `scripts/story.gd` — briefing / story cards.
- `scripts/player.gd` — squad member, human or AI-controlled ally.
- `scripts/enemy.gd` — roster fighter / Apex boss.
- `scripts/destructible.gd` — crates and breach objectives.
- `data/roster.json`, `data/mode_mission.json` — roster + mission config.
- `assets/kika_atlas.png` — real Kika art from the SP-01 pilot.

## Art route

The GitHub connector is text-only: it cannot push binary PNG files
(a base64 upload stores the base64 text, not the image — verified Nov 30
with crate.png, removed again). So art ships through Drive, the queue's
established art route, and the SP-09 web-export step assembles Drive art
+ branch code.

Until the art lands, the branch still runs: every texture load has a
procedural fallback generated in code (colored placeholder figures,
tiles, crates). Drop the real PNGs into `assets/` and the loaders pick
them up automatically — no code change. The Kika atlas
(`assets/kika_atlas.png`, SP-01) is picked up the same way.

## What is a stand-in (and who owns the real thing)

- Kika's sides are mirrored front-walk frames — the pilot atlas has no
  side row. **SP-06 (Specter)** delivers true 4-direction angles.
- The other nine fighters run a training-kit stand-in
  (`kit_final=false` in `data/roster.json`) and the training-bot sprite,
  tinted by class. Real kits land with the Rev 02 data; real sprites
  with **SP-06/SP-07 (Specter)**; enemy/ally AI and ability
  implementations with **SP-08 (Codex)**.
- The Kika atlas loads only when `assets/kika_atlas.png` is present;
  without it the player falls back to the procedural frames, so the
  branch always runs.
