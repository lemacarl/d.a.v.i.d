# Shepherd King: 3D view

Since 0.5.0 every stage is shown as a lit, real-time 3D world (Godot 3D, Compatibility renderer, no extra
assets: every model is built from primitive meshes at load). The game rules did not move: stages still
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

## Files

| File | What it does |
|---|---|
| `view3d/view-3d.gd` | Camera, light, environment, the mapping, mirror discovery |
| `view3d/kit-3d.gd` | Shared meshes and materials; people, sheep, lion, bear, props |
| `view3d/mirror-3d.gd` | Base stand-in (placement, blink when hurt, walk bob, heading) |
| `view3d/mirror-actors.gd` | Stand-ins for every field actor |
| `view3d/mirror-shapes.gd` | Terrain by role, maze walls, charge lane, falling rocks, trees, houses |
| `view3d/mirror-scenes.gd` | The drawn scenes as 3D sets |
| `view3d/sets-3d.gd` | Per-stage camera, light and scenery, cutscene dioramas |
| `view3d/mirror-factory.gd` | Which stand-in each node gets |
| `tools/shot.gd` | Dev helper: render any stage to PNG (see the header for the Xvfb command) |

## Not done yet

- Title, chapter select, Blessing cards and summary screens are still 2D menus.
- Not yet measured on the Google TV box: the view uses no real-time shadows (blob shadows), shared
  materials and a handful of omni lights, but frame time on armeabi-v7a needs an on-device check.
