# OUTLIERS — Sprint 01 integration

This is the active web-first combat development branch, replacing earlier prototype workstreams. All contributions target `sprint-01-integration` through small reviewable PRs. Do not merge into main or deploy without director approval.

## Vertical slice
One indoor qualification facility, fixed-position turn-based combat, three playable heroes against four training Commons (two damage, one tank, one support). Mobile landscape and desktop. Direct start, targeting, turn order, energy, health, legal actions, AI, win/loss and restart. No selection screen, economy, multiplayer or narrative expansion in this sprint.

## Workstreams
- Engineering: Specter/Codex — import the current tested web combat engine; separate combat resolution from presentation; define stable visual event and asset contracts. Reuse approved character behavior, not old prototype scripts.
- Character direction: ChatGPT — preserve approved character identities and mechanics; redraw, do not redesign. Establish one accepted master and matched poses before batch production.
- Experience direction: Muse — facility composition, loading screen, icon-first HUD, ability icons, visual effects and action choreography. Work against approved visual identity masters, not independently redesigned heroes. Bold ink, graphic cel shadows, simple color shapes, cohesive lighting and recognizable silhouettes. UI sits above scene; separate VFX from sprites and mechanics. Each ability needs an identifiable source, readable action/trajectory, impact or effect, and recovery; persistent status cue where appropriate. Provide a sprite/FX manifest and mobile-scale proof.

## Integration rules
- Single runnable game, no parallel competing prototypes; use feature branches off the shared integration branch.
- Plan the root web entry point and separate engine, presentation, assets and tests. Engineering owner agrees exact paths before other work edits shared files.
- Private production references, unreleased art, credentials and unpublished materials remain out of this public repository unless authorized. Use approved/cleared replacements for integration; never substitute redesigned identity as final art.
- Acceptance: playable 3v4, distinguishable powers, melee sprint/impact/recovery, support and ranged feedback, readable mobile controls, actual game screenshots and repeatable test evidence. Final art acceptance and release require director review.
