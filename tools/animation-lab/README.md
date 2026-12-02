# Outliers: 2D cutout lab

Standalone Godot 4 engineering experiment. Import this directory's project.godot
and run the main scene. W toggles walking/idle, Space casts, Tab swaps between
two differently proportioned placeholder bodies; 1–4 highlight a view.

The same AnimationPlayer clip bank drives four view-specific joint layouts
and both bodies. The left-hand color is attached to anatomy, not mirrored
with a whole-card texture. Cast windup, commit and recovery are demonstrated
with a test event; 0.32 seconds is a lab value, not an Outliers kit rule.

This uses ordinary parented Node2D pivots (rigid cutouts), not weighted mesh,
3D, or inverse kinematics. Production art would replace the procedural parts
with separated transparent layers. View-dependent shapes, layer order,
asymmetric props, foot planting, character-specific impact poses and timing
still require visual review. This is not a production puppet or style sign-off.
Nothing changes the existing game, hosted preview, roster or character art.

Run: godot --headless --path . --script test_lab.gd

Reference: https://docs.godotengine.org/en/stable/tutorials/animation/cutout_animation.html
