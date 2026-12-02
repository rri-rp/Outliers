# OUTLIERS — Integration Contract (INTEGRATION-01)

One game. This file is the shared base every lane builds on.
Director: Isaiah (canon, visual locks, major gameplay, releases).
Specter: production coordination, verification, animation.
Codex: Godot combat implementation. Muse: integration, World/UI.

## Base

- Integration branch: `integration` (pinned from SP-05 root
  `8805cb7d`). Branch every ticket from `integration`; PR back to
  `integration`. `main` stays untouched until the director approves
  a merge or release.
- Project root is the repo root: `project.godot`, `scripts/`,
  `scenes/`, `data/`, `qa/`. Godot 4.7.2, GL Compatibility,
  960×600. The old `prototype/` runtime is reference only — port
  its proven pieces (Kika Current, objective HUD, room preflight,
  cutout lab) into this project; never merge it wholesale.
- Public repo is code-only. Art packs and full character contracts
  stay in Drive/Notion; code references them by manifest, never by
  committing unpublished art or lore.

## Launch (clean checkout)

```bash
git clone https://github.com/rri-rp/Outliers.git
cd Outliers && git checkout integration
godot --path .            # windowed
godot --headless --path . # headless boot
GODOT_BIN=/path/to/Godot_v4.7.2-stable_linux.x86_64 bash qa/run.sh
```

`qa/run.sh` imports the project, then runs the shell smoke
(full mission loop with simulated keys) and the integration
smoke (contracts below). Both must exit 0. Web export (SP-09)
uses the same project; export presets live in
`export_presets.cfg`.

## Shared interfaces (change only by PR to `integration`)

Code: `scripts/interfaces/actor_contract.gd` ·
Schema: `data/profile_schema.json`

- **Actor input** — human and AI actors consume the same shape:
  `move` (Vector2), `aim` (Vector2), `dash`, `basic`,
  `ability_1` (signature), `ability_2..4` (reserved slots).
  InputMap actions: `move_*`, `dash`, `attack`, `ability`.
- **Action lifecycle** — `IDLE → STARTUP → COMMIT → RECOVERY →
  IDLE`. Cancel is legal only in STARTUP and spends no cooldown.
  Preview geometry must equal effect geometry: what the windup
  shows is exactly what COMMIT applies.
- **Profiles** — data-driven JSON per `profile_schema.json`.
  Numbers come from the latest Notion character contracts; the
  schema approves shape only. `kit_final=false` fighters use the
  training-kit stand-in until their kits land. Validate with
  `OutliersActorContract.validate_profile()`.
- **Animation states** — `idle`, `move`, `windup`, `commit`,
  `recovery`, `hit`, `down`. Specter owns clips; combat asks for
  states, never clip paths. Placeholder actors (silhouette +
  state-driven tint/scale) satisfy the interface until pilot art
  passes — final art never blocks systems.
- **Mission events** — `scripts/events.gd`: L1 elimination
  (defeat target from `data/mode_mission.json`), L2 breach
  (objectives), L3 boss → extraction. Squad is exactly 3 distinct
  non-Apex fighters. Boss eligibility is single-sourced in
  `OutliersActorContract.boss_pool_for()` (no squad duplicate;
  Siege never bosses Protocol Support).

## File ownership (one owner per file, claim before write)

- **Muse — Integration + World/UI:** `project.godot`,
  `scenes/main.tscn`, `scripts/main.gd`, `scripts/events.gd`,
  `scripts/roster.gd`, `scripts/story.gd`, `scripts/respawn.gd`,
  `scripts/interfaces/`, `data/mode_mission.json`,
  `data/roster.json`, `data/profile_schema.json`, `qa/`,
  `INTEGRATION.md`, web export.
- **Codex — Combat:** `scripts/player.gd`, `scripts/enemy.gd`,
  `scripts/destructible.gd`, `scripts/dummy.gd`, their scenes,
  new `scripts/combat/` primitives, `data/<fighter>.json`
  profiles (values from Notion contracts; no kit redesigns).
- **Specter — Animation + verification:** `tools/animation-lab/`,
  animation manifests/adapters, private art packs (Drive),
  room-preflight checks, test criteria in the work order.

## PR rules

One ticket per PR, branched from `integration`. PR body carries:
what changed, headless results (`qa/run.sh` output), desktop
actual-input proof for anything playable, known limitations.
Draft until checks are green. No new features, no kit redesigns,
no merges to `main`, no releases without director approval.

## Checkpoints

Dec 3: combat primitive proof + Kika cutout demo in this runtime.
Dec 4: featured squad Kika/Tensile/Rig + one boss integrated;
feature freeze. Dec 5: capture from the pinned build (continuous
selection → briefing → L1 → L2 → L3 → extraction/results,
loss/retry verified). Dec 6–7: bugfix only. Dec 8: portfolio.

## Known blockers (honest list)

- Windowed/browser/iPhone play of the current head is not yet
  re-verified after the Dec 1 QA fixes; headless is green.
- Kika's pilot atlas mirrors left/right (two real angles);
  four-direction art is Specter's ART-01 gate, not a systems
  blocker.
- CHR numbers for Rook/Hertz/Bastion/Grit are TBD in
  `data/roster.json`; Kika stat mismatch (kika.json vs Notion)
  closes under CONTRACT-01.
- L2 breach + Kika-as-player are built defaults awaiting the
  director's one-line confirm.
