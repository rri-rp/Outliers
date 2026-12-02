# Actor visual adapter

This is a render component for the root Outliers game, not a second
game or a cast timer. The actor owns position, cooldown, input and
damage. After adding the adapter as a child, call
`configure(StringName(character_id), legacy_sprite)` once per skin,
then `present(motion, locked_aim, phase, action_id)` from the resolved
actor state. Aim and motion must use the same coordinate basis; the
latest nonzero aim is passed during a cast. Supported phases:
idle, move, aim, windup, commit, recovery, hit. Pass actual hit status
only while it is visually active. Do not advance gameplay from animation.

The Kika movement sheet must be 1024×1440 (256×288 tiles); the Current
sheet must be 1296×864 (324×288 tiles). Each uses columns east,
south, west, north and a ground/feet pivot 267 pixels down. The
expected local asset paths are defined on the adapter. The files are
not hosted in the public repository: place the approved artwork in
a private build only. An absent/mismatched movement sheet keeps
the game's own placeholder. Without a valid Current sheet, the
movement sheet supplies a generic cast pose without changing play.
Broader kit motion and final art remain separate.

From the root project:
```sh
godot --headless --path . --editor --import --quit
godot --headless --fixed-fps 60 --path . --script qa/animation_pilot.gd
# With the optional private sheets installed:
godot --headless --fixed-fps 60 --path . --script qa/animation_pilot.gd -- --require-art
```

The test uses normal game entry and movement and injects phase
samples into the renderer. It does not demonstrate that the new
combat runtime sends those phases or validate their game rules.

With the combat hookup draft applied to the same checkout and the
optional private sheets installed, the following opt-in check verifies
that normal keyboard input reaches the actor-owned adapter. It does not
inject phases or add the adapter from the test:

```sh
godot --headless --fixed-fps 60 --path . --script qa/animation_combat_link.gd
```
