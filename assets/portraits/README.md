# Dialogue portraits

320x320 PNG layers drawn in 10 px blocks. Pixels in the 10 greys of the Library palette take a palette ramp;
every other colour is kept. The layer art is the project's own (the stickman from Character-Forge, `hub`); the portrait system (live faces, blink and talk) is from the StarSin Studios collaboration. License: [LICENSE.md](LICENSE.md).

| Files in `base/` | What |
|---|---|
| `skin` | the stickman head and shoulders |
| `face_<mood>`, `face_<mood>_half` | face and its half-way frame, for neutral, happy, sad, angry, content, bored, laugh, shy, sleepy, smug, surprised, thinking |
| `blink` | closed eyes |
| `mouth_1` .. `mouth_4` | `mouth_1` closed (not drawn), 2-4 open shapes while talking |

Eyes are cut from the rows above 210 and the mouth from the rows below.

The stickman has no hair and there is no accessory art yet, so the maker hides those rows until a style exists.

## Adding a style

- Hair: `hair/<name>/hair.png` and `hair_back.png`, then add `<name>` to `PortraitLooks.HAIR`.
- Accessory: `accessory/<name>/accessory_1.png` .. `_4.png`, then add `<name>` to `PortraitLooks.ACCESSORY`.

## In a timeline

`Name (happy): text` sets the mood of that line; without it the face is neutral. Do not `join` the character.
