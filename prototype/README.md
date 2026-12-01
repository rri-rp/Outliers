# Outliers: Field Training — v0.3 combat engineering playtest

This is the shared public code-only checkpoint. It runs with schematic markers when local sprite art is absent. Never commit unreleased artwork, deployment bundles, credentials, or secrets.
Authoritative game source. This is a private engineering checkpoint, not the capture build, release, final balance, or final visual treatment. Open `project.godot` in Godot 4.7.2, import, and press F5. The Web Preview exports the same project; it is not a remake.

**Play:** Select Kika, Rig or Tensile and Assist, Standard or Challenge. Lead plus two allies; six reserve Standards; maximum five fielded identities. Kika's prototype Current guards the squad and cues support, Rig empowers two pulses, and Tensile's Harden protects him and creates space. Defeated AI actors vacate their slot and must wait six seconds before a safe return or reserve rotation, not a second instance. Enter continues briefings, WASD/arrows move, click or Space pulses, Shift dashes, Q uses the ability, E interacts, R retries. On a phone, stay in portrait and use the large dock below the arena, or rotate to use the in-arena controls. Tap the arena to aim/fire in portrait; the Pulse button aims toward a nearby visible opponent or uses movement heading. Reach the checkpoint defeat counter (6 Assist / 10 Standard or Challenge), deliver the relay, defeat one of Fuse or Protocol Siege during recovery, and extract. The Apex is drawn once per new run and preserved on room retry. Fuse warns with a circular zone; Siege with a locked lane. All values provisional. Kika uses a replacement, unmirrored 4-direction action sheet. Other actors still use named schematic markers. The pulse and Current have their own key poses; the run cycle is short and does not yet meet production sign-off. Muse and Specter are still refining encounters and visual presentation.

## Working contract and ownership
- Put shell/content changes on a branch from the reviewed prototype baseline. Content work primarily owns `content/`; controls, combat runtime and QA own `runtime/` and `qa/`. Use a draft PR with steps to run and the tests performed. Treat the game as an in-development prototype.
- `content/rooms.json` room order is `clear`, `deliver`, `boss`. Required room fields are `id`, `title`, `brief`, and `goal`. `transition` is short objective story copy. Keep it concise for 16:9 and touch.
- `obstacles` are [x,y,w,h], `breakables` [x,y,w,h,hp] (even an empty list overrides the relay fallback). A live breakable blocks movement, sight, and line attacks; zero HP opens that lane. `sentries` are up to two [x,y] slots, filled with distinct reserve characters in this checkpoint. `core`, `socket`, and `spawn` are [x,y] positions. Board x=74–1206, y=155–610; walk floor y=260–610 reserves sprite headroom; start (190,385), exit (1150,390). Use optional `walk_width` (1132–2400) to extend any room horizontally, and optional `exit` as world [x,y], or let the exit move with the east boundary. The camera scrolls horizontally while HUD and touch targets stay fixed. The checkpoint defaults to 1470 wide. Coordinate runtime changes for new verbs as needed. A `defeat_target` in the clear room overrides the difficulty default. Apex selection draws from Fuse and Protocol Siege; two telegraph shapes dispatch through one warning / impact / vulnerability loop. No canon moves or final balance inferred.
- Optional local Kika art: `art/kika_action_v2.png` is a four-by-five 1024x1440 sheet with 256x288 cells and a (128,267) ground pivot. Columns east/south/west/north, rows idle/stride A/stride B/pulse/Current. No art is required to build and run the public source.

## Combat implementation
- Allies choose two flank offsets around the nearest threat, route around solid cover, and fire independent tracers and cooldowns. The two active standard opponents close or hold at different distances, commit a visible warning, then resolve a bounded zone only if line-of-sight remains. Breakables refresh ground navigation when removed.
- Camera uses world coordinates for aiming and map motion but stays screen-fixed for menus and controls. This is a scrolling three-quarter action-camera prototype, not final isometric projection or a full campaign.
- Active cap, reserve timers, mission order, phone input, and random Apex variant remain in place. Combat timings and placeholder role tuning are non-canon.

## Run checks
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script qa/test_mission.gd
godot --headless --path . --export-release "Web Preview" /absolute/output/index.html
```
Use the matching 4.7.2-stable non-threaded Web export template. Headless coverage tests input handlers and objective/roster logic in the actual scene; it does not substitute for a desktop or iPhone end-to-end run.
