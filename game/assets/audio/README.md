# Audio integration points

This folder intentionally contains **no audio files**. Project Nexus does not
ship placeholder or copyrighted audio; the UI stays silent until real assets are
added here.

`game/scripts/audio/sfx.gd` resolves a cue by trying
`res://assets/audio/<cue>.ogg` first, then `res://assets/audio/<cue>.wav`.
When neither file exists the call is a silent no-op: no node is created and no
gameplay or test behavior changes.

## Cue names

| Cue | Trigger |
|---|---|
| `draw` | A card is drawn. |
| `summon` | A unit is deployed. |
| `technology` | A technology card resolves. |
| `attack` | An attack starts. |
| `impact` | Damage is applied (unit or commander). |
| `destroy` | A unit is destroyed. |
| `heal` | A unit or commander is healed. |
| `shield` | A shield is granted or absorbs damage. |
| `end_turn` | The player ends the turn. |
| `turn` | A turn begins. |
| `victory` | The player wins. |
| `defeat` | The player loses. |
| `select` | Reserved for selection feedback. |

Keep the filename equal to the cue name. Short, mono-compatible OGG or WAV
clips are preferred for mobile. Do not commit audio you do not have the rights
to distribute, and record its license here if it is third-party.
