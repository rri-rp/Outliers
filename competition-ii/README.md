# OUTLIERS / Competition II
Two independent, static, private web builds. Same Juniper Street, opponents, 4v4 opening and HP. No traversal or card economy. A1 attacks from fixed slots (melee approaches and returns); B1 has front/back × two lanes per side. Frontline screens melee into its backline; Triage requires adjacency; Castle and Interpose swap allies; Slip can occupy a vacant rank; Collapse can splash adjacent rivals. Movement never has a standalone control.

## Play and edit
Unzip. Open line/index.html or formation/index.html in a modern browser. No package install. The same engine.js, ui.js, CSS and editable SVG/WebP asset directory are included in each playable folder. Edit one source and copy shared files to both; mode.js is the sole variant switch. For rule QA, run node test.cjs from the root (which imports the shared reference engine). Browser fixtures and captures are not part of private deployments.

## RPG adaptation (prototype values, not canon)
| Character | Action | Test adaptation |
|---|---|---|
| Protocol Support | Utility Pulse | 13 ranged base damage |
| | Disruptor Drone | 18 HP, automatic 5 damage/strip and next-strike impairment |
| | Patch Drone | 18 HP, heals weakest ally for up to 6 per round |
| | Guard Drone | 18 HP, automatic shielding and ranged intercept |
| | Emergency Override | 18 heal + cleanse |
| Rook | Spatial Bolt | 14 ranged base damage |
| | Reserve | 25 HP stationary medical hub; 6 heal, 12 when Rook attends; B1 lane |
| | Triage | 23 direct heal; B1 self/adjacent |
| | Castle | 9 heal + 14 shield; B1 swap |
| Bastion | Shield Ram | 19 base damage, automatic approach and return |
| | Projected Barrier | 26 HP, independent barrier absorbs incoming damage; B1 lane |
| | Interpose | 19 shield; B1 swap |
| Saturn | Ring Strike | 17 base melee, +6 while carried |
| | Cast Ring | 14 damage and non-targetable field anchor |
| | Slip | 13 damage; can change rank in B1 if destination vacant |
| | Collapse | 21 at ring; adjacent 9 splash in B1 |
Cooldowns, limits and targeting rules are in engine.js. Standard ranged hits lose 4 to surviving van cover in its lane. Rook Checkmate, Triage mitigation, Saturn True Duel, multi-ring capacity, separate Bastion Lend/Screen and Full Coverage are out of this slice. Protocol deployables use one of each drone per owner; health, position and turns are separate from personnel. Constructs are removed when their owner falls. Enemy Tactical AI ranks attacks, deployment and heals; no difficulty selector.

## Integrate an existing character
1. Resolve the latest Notion character contract. Preserve identity, classification and source art provenance; flag any ability not portable without changing the core format.
2. Trim their approved full-body alpha WebP to the silhouette; add it to assets and the art map in ui.js. Keep transparent edges and readable arms/silhouette at 844×390. Use an existing impact treatment before proposing new rig work.
3. Give the character a unique ID, side and open rank/lane in the test fixture. Define kit in engine.js using existing target/action types; assign numeric test values and cooldowns in one table. Keep a new construct in objects with owner, HP, coverage and round trigger, not in personnel or turn order.
4. Test both formats with the same numbers and starting encounter. Test invalid targets, protection, overlap, KO cleanup, re-deploy, neutral cover loss and no live targets. Play through touch-size layouts and physical Safari before scoring. Add more authored poses only where animation readability calls for it.

## Evidence and limits
Playable hero cutouts are approved artwork from the OUTLIERS Media asset set (no character redesign). street.svg is authored Juniper Street vector background from the previous experiment; drill-rival.svg is a temporary opponent illustration re-used in distinct color treatments. Vehicle and ability marks are editable vectors; Lato font license is included. No replayed animation or artwork should be inferred to establish canon.

Animations are pose-like transforms over isolated approved art: approach/return, recoil, knock-out tilt and separate streaks/impact bursts. No limb rig, authored directional pose set, or new background illustration. This is a combat-format comparison, not the Rig pipeline approval. Mobile measurements use Chromium viewport fixtures, not physical iPhone testing. Captures are browser-driven gameplay replays of the playable HTML UI with a compact recording overlay, not frame animation mockups.

### Run results
- A1 and B1: 24 player actions to victory, then verified restart. Tested layout at 844×390 and 390×844; all eight character images decoded. Early landscape clipping was fixed before the final capture.
- Both replays show a Protocol drone, Rook station and Bastion barrier active together and a destroyed vehicle losing cover. B1 also confirms a Castle swap and a living melee-screened target that A1 permits. Each replay includes real enemy turns.
- Direct engine tests: 18 pass, including all five friendly constructs at once with all personnel slots occupied, autonomous effects, drone/medical station/barrier/vehicle destruction, owner-defeat cleanup, invalid targets, cover loss and both victory/defeat paths. The drone/station/barrier destruction matrix was run at engine level with low-HP fixtures; the video demonstrates the van's destruction, not all combinations.
- Hosted checks: both private version 2 HTML responses contain the expected entry, and all other served files matched the final archives byte-for-byte. Physical iPhone and Safari remain unverified.
- Effort: approximately six minutes wall clock from assignment to verified replays with parallel work and extensive reuse. Engine/rule fixtures roughly four minutes of concurrent elapsed work. Not a measured forecast for new character art or production animation.
