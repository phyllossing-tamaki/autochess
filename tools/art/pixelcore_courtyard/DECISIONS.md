# DECISIONS — 俯视像素庭院（pixelcore comparison piece）

Deliverable: still
Anchor: none

FRAME      960×540 internal, 1 art px = 1 internal px, nearest 2× to 1920×1080 for the comparison.
           Camera locked, straight top-down with the wall/gate drawn as elevation (2.5D, the convention of the
           reference map). The smallest thing that must read is a grass blade / crack (1–2 px).
INPUT      One reference: assets/sprites/maps/a2_12/bg_sharp.png (a top-down/oblique ruined courtyard).
           Its layout (gate top-centre, paving centre, trees at the corners, crates/banners/torches, grass and a
           gravel road outside) and its value order are the authority; its rendered pixels are not copied.
PLANES     bg: distant wood canopy (z 0.90, parallax .25, 22 % haze, 1–2 tones, flat-ish crowns).
           play: grass ground (z .556), paving (.508), path (.495), wall/gate (.467–.485), props (.43–.48).
           fore: two unlit leaf clusters at the near corners (z .14, 2 tones, broken edge).
SHAPES     14 masses: grass field, worn courtyard slab, dirt way, ruined wall, gatehouse, arch ring, two banners,
           eight tree crowns (four on play, four on bg), two crates, three braziers, two side columns, two broken
           stumps, rubble/drums, two flower beds, a compass medallion. Edges: chip/wobble on stone and crowns,
           scallop on foliage, 1 px seams kept whole.
FORMS      grass/court = formPlane (pitch 25, yaw 9) so the top light bites; trees = formRelief + domed clumps;
           wall = formFlat courses + a formPlane top; arch ring = flat + radial normals; columns/braziers =
           formRound cylinder/cone; crates = formBevel/plane faces; banners = formRidged folds.
MATERIALS  stone: warm limestone ramp, courses+grain+marks; grass: grain+marks, 6-step ramp; wood: boards; sand:
           grain; banners: streaks/folds; metal: flat dark; flame: emissive ramp. All pattern cells are in surface
           px so they foreshorten with the plane. No textures, no sprite sheets.
LIGHT      Key from the upper-left (azimuth 122°, elevation 46°), warm [1.0,.90,.76], intensity 1.68; cool-warm
           fill .16/.145/.14; one key + 3 torch point lights (x 318/642/480, radius ~S.px(120), warm); bloom only for
           the flames (halo 0); contact AO (bakeOcclusion) and a baked cast (bakeCast, perByte 5, cap ~S.len(95))
           plus the renderer's depth shadows. No drawn halo, no painted sun.
PALETTE    48 colours: 8 material ramps (stone 6, grass 6, wood 5, sand 4, red 4, teal 4, metal 2, flame 4) +
           12 torch-lit stone/wood/grass steps + 1 daylight sky accent. Counted with paletteBudget.
FORMAT     deliverable still; shots/final.png 1920×1080 (2× internal), final_prelut.png, final_light.png.
           BANNED: sprite sheets, pasted reference pixels, photographs, painted light, halo sprites, text.
QA         final at 1× and 2×, prelut (mass/value order), light (key + 3 pools + shadows), normal, occlusion.
           shot.mjs --strict: 0 console errors / 0 exceptions / 0 failed requests / 0 GL errors. Seeded, still.
