# ART DIRECTION — Project Nexus

## Identidad visual

PROJECT NEXUS uses an original military science-fiction look: dark orbital
environments, metallic panels, holographic accents, faction-colored light, and
high-contrast typography designed on a portrait logical canvas. That canvas
expands to desktop widths; the Android runtime is landscape-only, so the wide
composition is the presentation seen on phones and tablets.

## Palette and factions

- Backgrounds: deep blue-black and graphite (`#05080F`, `#080E1C`, `#101B31`).
- Interface accents: electric cyan (`#35E0FF`), blue, violet, and cold white.
- Danger and damage: red (`#FF4D5E`); rewards: gold (`#FFD166`).
- U.N.E.: steel blue, pale armor, and tactical red details.
- XENOS: acid green, dark organic tones, and purple bioluminescence.
- NEXUS: cyan, electric blue, and silver machine surfaces.
- Neutral cards: graphite and pale metal with restrained gold details.

## Cards and battlefield

The reusable card frame uses the faction for its visual accent and the rarity
for its border and gem. Every catalogue entry has its own original illustration
mapped from its existing ID in `core_set.json`. Units and technologies share
the readable card hierarchy but present different stats.

Faction identity is structural, not just a colour: UNE cards carry paired
rivets, welded seams and a tactical red service stripe; XENOS cards carry
stacked organic ridges, growth nubs and a vein along the frame; NEXUS cards
carry right-angled circuit traces with terminal nodes. Rarity adds finish:
rare cards get a secondary light line and base chevrons, epic cards get corner
energy nodes and edge conduits, and legendary cards get a gold filigree crest,
base fan brackets and edge shimmer. Costs sit inside a faction ring with a
diamond core; technologies carry a hex seal instead of combat stats.

The master card template gives the art window roughly 44% of its base height,
then separates faction/type identity, keyword-led rules text and the unit-stat
or technology footer. Unit stats remain visible directly on battlefield
cards. Card typography and content panels scale with the component rather than
being limited to a mobile-size arrangement on desktop. Three original SVG
examples in `game/assets/cards/test_art/` document UNE common, XENOS epic and
NEXUS legendary finishes without replacing catalogue illustrations.

All master-template variants retain the same 176×272 logical outer dimensions.
Longer rules text receives more vertical room while the art window contracts;
the art keeps a minimum height, and headings shrink or wrap to two deliberate
lines to stay inside the header. The deck editor follows the same readable
hierarchy, with framed three-column panels on desktop and a scrollable stacked
layout on narrow screens.

The battlefield uses an orbital combat environment, separate commander panels,
two unit rows, a turn indicator, energy and deck counters, a hand, and a large
end-turn control. Over the generated backdrop, `BoardBackdrop` adds hangar
trusses, faction atmosphere at each deployment end, side rails, a central
confrontation seam and slow ambient motes. `DeployField` replaces plain empty
slots with five broken holographic pads per side, alignment ticks and a scanner
sweep. Both layers follow the global FX and reduced-motion settings, so the
arena can become fully static without changing readability.

Commander panels integrate the portrait, frame, HP/shield bars and resources.
Damage flashes and jolts the portrait, adds an impact ring and a signed red
amount; healing washes the portrait green with ascending motes; shields add cyan
rings. Attacks fire a faction-coloured energy beam from attacker to target.
Deployments send the played card from the hand to its slot before the unit
settles. These reactions mirror engine results and never resolve or alter
combat.

In landscape, combat keeps the same reading order as the desktop composition:
enemy commander at the top, enemy board, compact turn rail, player board, then
player commander, hand, deck/energy, and actions at the bottom. Board rows use
the full 218 px logical height, so a deployed unit keeps its art, name, cost,
attack, HP, and status/effect text inside its zone. The hand receives the
remaining height and its cards are rebuilt only when the available scale
changes. This reallocation keeps the approved card and unit sizes intact.

Collection, deck building, packs, missions, profile, and the main menu use the
same palette, typography, panels, and button treatments as combat. They share
the global landscape lock on Android without changing the portrait logical
canvas used by narrow windows and legacy captures.

## Sound integration

No audio files are bundled or invented. `Sfx` documents the cue contract
(`draw`, `summon`, `technology`, `attack`, `impact`, `destroy`, `heal`,
`shield`, `end_turn`, `turn`, `victory`, `defeat`, `select`) and silently
resolves `res://assets/audio/<cue>.ogg|wav` when a designer adds it. The
`select` cue is fired on hand-card and attacker selection. Missing cues are
no-ops, so gameplay, tests and exports stay unchanged.

## Typography and accessibility

Rajdhani Regular, SemiBold, and Bold are bundled for compact, legible sci-fi
labels. Its Open Font License is included at `game/assets/fonts/OFL.txt`.
Interactive controls target at least 48 logical pixels. The settings screen
offers global visual-effects and reduced-motion controls.

## Original assets and implementation

Images are generated by `tools/generate_art_assets.py` from deterministic
procedural drawing. This keeps the project independent of protected game art
and external runtime services. `docs/UI_VISUAL_SYSTEM.md` documents the UI
components, integration boundaries, layout checks, and capture workflow.
