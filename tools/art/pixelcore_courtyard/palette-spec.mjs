// The 48-colour palette of the courtyard: eight material ramps, plus the tones one warm torch light
// makes of stone, wood and grass (mixRamps). Kept in its own module so `paletteBudget` counts it in Node.
import { mixRamps, hexToLinear } from './engine/pixelcore.js';

// warm limestone: the court and the wall are the same rock, seen in sun and in shade
export const STONE = [0x1b1815, 0x3c362d, 0x625a4b, 0x897e69, 0xb0a48a, 0xd6c9a9];
// a sunlit lawn: dark teal shade, yellow-green crests
export const GRASS = [0x0a140e, 0x122518, 0x1e3d22, 0x2f5c2e, 0x447d3c, 0x68a050];
export const WOOD = [0x1a120e, 0x33221a, 0x523626, 0x7a5233, 0xa37445];
export const SAND = [0x3a2f21, 0x5f4c33, 0x8b7050, 0xbaa077];
export const RED = [0x3a0f12, 0x71211c, 0xa53a2a, 0xd05f3d];
export const TEAL = [0x0d1d1e, 0x1c3b3a, 0x2f6258, 0x4f8a76];
export const METAL = [0x191b20, 0x30343c];
export const FLAME = [0x7a2a0e, 0xd45f17, 0xffa63a, 0xffe6a6];
// daylight seen through the gate: the one cool note the warm stone needs
export const SKY = 0xa9c6cb;

export const TORCH = hexToLinear(0xffb066).map((v) => v * 1.45);
export const KEY_LIGHT = [1.0, 0.87, 0.70];

export const RAMPS = [STONE, GRASS, WOOD, SAND, RED, TEAL, METAL, FLAME];
export const NAMES = ['stone', 'grass', 'wood', 'sand', 'red', 'teal', 'metal', 'flame'];

export const SPEC = {
  ramps: [...RAMPS, ...mixRamps([STONE.slice(1), WOOD, GRASS.slice(1)], [TORCH], { steps: 4, fill: [0.13, 0.14, 0.19], from: 0.2, to: 0.85 })],
  colors: [SKY],
  names: [...NAMES, 'stone·torch', 'wood·torch', 'grass·torch', 'sky'],
};
