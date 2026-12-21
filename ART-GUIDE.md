# Panther Dash – art guide

Everything you need to swap art into the game. All the game art lives in `art/sprites` (characters,
enemies, pickups) and `art/backgrounds` (the scrolling scenery).

## The golden rules

1. **Same name, same size.** Replace a file by uploading a PNG with exactly the same file name
   (capital letters matter: `alienFly.png`, not `AlienFly.png`) and the same width and height in pixels.
   The game draws every picture at its own pixel size, so a bigger file shows up bigger in the game.
2. **Transparent PNG.** Anything that isn't a full background needs a transparent background.
3. **Keep the centre in the middle.** Each picture is placed by its centre point, so keep the character
   centred in the canvas the way the current file is. If a character moves inside the canvas, it will
   jump in the game.
4. **Animations are numbered frames** (`batBone01`, `batBone02`, …). Keep the same number of frames,
   or tell Marco how many you've drawn so the timing can be changed.
5. **Don't worry about colour matching.** Every picture goes through the game's "El Dorado" colour grade
   when it's added for real, so upload your own colours. In this repo you'll see your art before the grade.

## How to upload (no software needed)

1. On GitHub, open the `art/sprites` folder (or `art/backgrounds`).
2. **Add file → Upload files**, then drag your PNGs in.
3. At the bottom choose **"Create a new branch"** (for example `art-alien`) and click **Propose changes**.
   Working on a branch means nothing is built until you're both happy.
4. Tell Marco it's there. He takes it from the branch into both the iPhone and Android versions.

## How to see it in the game on your computer

1. Install **Godot 4.3** (free): https://godotengine.org/download/archive/4.3-stable/
2. On this repo's page: **Code → Download ZIP**, then unzip it.
3. In Godot: **Import**, pick the `project.godot` file in the unzipped folder, then press **Play** (▶ or F5).
4. To try a new picture, copy your PNG over the old one in `art/sprites` (same name) and press Play again.
   Controls: hold **Space** (or click and hold the left half of the window) to fly; click the right half
   to shoot. **Esc** pauses.

## Wanted for v1.0

### The alien (walker and flyer)

| File | Size (px) | What it is |
|---|---|---|
| `alienWalk.png` | 159 × 138 | Walking alien's body (the legs are separate pieces, below) |
| `alienWalkFire.png` | 159 × 138 | Same, firing its laser |
| `alienLegFront.png` | 36 × 84 | Front leg, swung by the game as it walks |
| `alienLegBack.png` | 33 × 82 | Back leg |
| `alienFly.png` | 159 × 174 | Flying alien |
| `alienFlyFire.png` | 159 × 174 | Flying alien, firing |
| `alienCrashed.png` | 220 × 220 | Shot-down alien on the ground |

The aliens face **left** (towards Axol); the game flips them when they need to face right.

### The bonus-stage enemy

| File | Size (px) | What it is |
|---|---|---|
| `bonusAlien.png` | 159 × 174 | The enemy that flies in formation in the space bonus stage. Faces **left**. |

The game shows it at about a third of its size (0.34×), so bold, simple shapes read best.
It's currently a copy of `alienFly.png` and can be redrawn on its own.

### Space (optional – placeholders work)

| File | Size (px) | What it is |
|---|---|---|
| `spaceHelmet.png` | 76 × 76 | Glass bubble helmet that pops onto Axol's head in space (mostly see-through) |
| `spaceComet.png` | 340 × 64 | Shooting star, head on the **right**, tail streaming left |
| `spaceConstStar.png` | 48 × 48 | A star in the constellations |

The Maya constellations (jaguar, quetzal, turtle, Kukulkan) are drawn as lines by code. If you sketch
any of them as a simple line drawing, Marco can turn it into the drawing-itself effect.

## For reference: other art in the game

| File(s) | Size (px) | What it is |
|---|---|---|
| `axolRun01`–`08` | 86 × 84 | Axol running (8 frames) |
| `axolRunBall01`–`08` | 86 × 84 | Axol running while holding the ball |
| `axolFly01`–`05` | 89 × 80 | Axol flying (5 frames) |
| `axolSkull` | 92 × 100 | Axol's ghost/skull after he's caught |
| `ball` | 30 × 30 | The bouncy ball |
| `batBone01`–`03`, `batFlesh01`–`03` | 180 × 120 | Demon bat in Xibalba: bones layer and flesh layer, 3 wing frames |
| `batEyeGlow` | 64 × 64 | The bat's glowing eyes |
| `quetzal01`–`05` | 185 × 150 | The quetzal bird (5 frames) |
| `maize01`–`08` | up to 43 × 47 | Spinning maize (8 frames, thinner mid-spin) |
| `helmetEyes`, `helmetMine` | 220 × 220 | Helmet hazards |
| `alienBoom01`–`09` | 200 × 200 | Explosion when an alien is shot |
| `stoneShard01`–`04`, `spiritMote` | various | Crumbling stalactite pieces and spirit sparks |
| `sun`, `moon` | 320 / 300 square | Sun and moon |
| `cloud01`–`08` | various | Clouds |

Backgrounds in `art/backgrounds` are layered strips for each time of day (`bg_dawn_back`, `bg_dawn_mid1`,
…, `bg_dawn_front`) plus the sky gradients (`*_sky`). Ask Marco before changing these: they have to tile
seamlessly left to right.
