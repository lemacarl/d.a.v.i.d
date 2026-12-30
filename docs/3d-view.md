# Shepherd King: 3D view

Since 0.5.0 every stage is shown as a lit, real-time 3D world (Godot 3D, Compatibility renderer; every
model is built in code at load). The game rules did not move: stages still
run on the 1920 x 1080 play plane, so every stage contract, balance number, test and scripted outcome
is exactly as before.

## How it works

- `StageHost` adds a `View3D` (`view3d/view-3d.gd`) for each stage it loads and attaches it to the stage.
- **Screen-exact mapping.** A play-plane point `p` is shown at the ground point the 3D camera sees at screen
  pixel `p` (the camera ray through `p` meets the ground). What a stage tests with 2D radii is therefore
  exactly where it appears on screen, while bodies, trees and walls stand up in perspective. Markers
  that are better flat (sight discs, rings, prompts, the harp note highway, goal zones) stay 2D and still
  line up. `tests/test-view3d.gd` checks the mapping to within half a pixel.
- **Mirrors.** For each stage node the kit knows, `MirrorFactory` builds a `Mirror3D` that copies position,
  heading, visibility and state every frame. A mirrored node stops drawing in 2D by clearing its canvas
  `visibility_layer`; it keeps `visible`, which the rules read. Actors that draw both a body and a marker
  skip only the body while `View3D.active` is on.
- **Roles.** Plain shapes a stage builds (`StageUtil.make_rect`, the dark path, tents) carry a `role` meta
  (`rock`, `water`, `cave`, `brush`, `path`...). A shape with no role is a marker and stays 2D.
- **Sets.** `view3d/sets-3d.gd` picks camera, light and scenery per stage type, and the small dioramas
  shown behind cutscene lines (valley of Elah, Saul's tent, Jonathan's field, Ziklag smoke...).
  `view3d/mirror-scenes.gd` holds the bigger drawn scenes (1.1 hills, Jesse's house, harp room, ark parade,
  the 4.8 night hills).
- Field stages use a three-quarter camera (34 deg FOV, 40 deg pitch). Models keep roughly their 2D
  on-screen size with depth (`View3D.depth_comp`) so a hit radius looks the same across the field.

## The drawn look (pen and wash)

Everything solid is drawn as an ink-and-watercolour illustration: natural proportions, soft stepped light,
pen hatching in the shade, drawn creases, and an ink outline.

- **One material.** `Ink3D.material()` draws every solid model; `Ink3D.ground()` draws ground, floors, walls
  and water; `Ink3D.shadow_material()` presses a model flat along the sun's rays as a hatched shadow. They are
  unshaded: light is worked out per vertex from global shader values (`[shader_globals]` in
  `project.godot`), which `View3D._light()` sends from its sun, ambient light and lamps. A lamp must come from
  `Sets3D.lamp()` to be seen, and at most six show at once.
- **One mesh per moving part.** An `Ink3D.Pen` draws lofts, balls, rods, boxes and hoops into a single mesh.
  Paint is vertex colour, creases sit in `UV2.y`, and the outline is a second, inside-out copy of the shape
  that the shader pushes a few pixels outward (`UV2.x = 1`). A person is 5 to 7 draw calls, where loose
  primitives took about 25. Shapes and painted meshes are cached and shared.
- **Detail by camera.** Field cameras set `Ink3D.fine = false`, which leaves out eyelids, ears and similar.
- **Walking.** `Mirror3D.rig()` finds the limbs (`LegL`, `LegR`, `LegA*`, `LegB*`, `ArmL`, `ArmR`) and swings them.
- **Textures.** `view3d/ink-hatch.png` and `view3d/ink-ground.png` come from `tools/make-ink-textures.py`; the
  picture behind the menus and the portraits on the chapter cards (`ui/chapter-1.webp` to `chapter-5.webp`) come
  from `tools/draw-menu-backdrop.gd`. All are original.

## Files

| File | What it does |
|---|---|
| `view3d/view-3d.gd` | Camera, light, environment, the mapping, mirror discovery |
| `view3d/ink-3d.gd`, `view3d/ink*.gdshader` | The drawn look: materials, light, the mesh-drawing Pen |
| `view3d/shader-warmup.gd` | The loading bar before the title. It compiles every 3D shader once, so stages open without a freeze. Each shader costs about a second on a slow driver, so the 3D view uses only four: ink, shadow, ground (also plain paint) and glass (all see-through things). A new one needs a line here |
| `view3d/kit-3d.gd` | People, animals and props, drawn with the Pen |
| `view3d/mirror-3d.gd` | Base stand-in (placement, blink when hurt, walk bob, heading) |
| `view3d/mirror-actors.gd` | Stand-ins for every field actor |
| `view3d/mirror-shapes.gd` | Terrain by role, city, charge lane, falling rocks, trees, houses |
| `view3d/mirror-scenes.gd` | The drawn scenes as 3D sets |
| `view3d/sets-3d.gd` | Per-stage camera, light and scenery, cutscene dioramas |
| `view3d/mirror-factory.gd` | Which stand-in each node gets |
| `tools/shot.gd` | Dev helper: render any stage to PNG (see the header for the Xvfb command) |

## Not done yet

- Title, chapter select, Blessing cards and summary screens are 2D menus over a still drawn picture.
- The drawn look has not been measured on the Google TV box yet. Against the look before it, a stage takes
  25 to 70 % fewer draw calls and about 1.5 to 2 times the triangles.
