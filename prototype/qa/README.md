# Mission preflight

Run from the repository root with Python 3.10 or later:

```bash
python3 prototype/qa/mission_preflight.py
python3 -m unittest discover -s prototype/qa -p 'test_mission_preflight.py'
```

Pass an alternate room JSON path to validate proposed content without loading Godot.
The preflight reports malformed room data and samples whether a legal approach exists to each
objective and exit. It considers solid cover, player clearance and breakables that can be reached
before they would need to be removed. It does not edit or convert room data.

This checker covers the code under `prototype/` and its stable `entry/relay/apex` room
contract. It is not intended for a project with a different room schema or for testing combat,
timing, visual quality, responsive controls, or replay. A passing preflight is not a substitute for
the actual uninterrupted selection-to-extraction run. Each root project should retain its own
Godot tests until an integration contract is selected and tested.
