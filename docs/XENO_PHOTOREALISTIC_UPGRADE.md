# XENO Photorealistic Upgrade — Branch Report

Branch: `xeno-photorealistic-upgrade`
Primary test device: Infinix NOTE 50S 5G (Dimensity 7300 Ultimate, Mali-G615 MC2, 8 GB RAM)
Fallback device: Samsung Galaxy A07

## Completed in this branch

- Physical architectural detail instanced with MultiMesh: window frames, reflective/lit glass, mullions, sills, balconies, railings, cornices, AC units, shop shelves and goods.
- Bangladeshi city detail: podiums, entrance canopies/columns/steps, parapets, roof tanks/pipes/pergolas, shopfronts, awnings, signs, market stalls, bus stop, drains and manhole covers.
- PBR texture sets generated in-project: albedo, normal and roughness maps for asphalt/concrete, facade normal detail, weathering, curtains and window reflections.
- Wet-road system: reflective puddles, darker/low-roughness asphalt in rain, lamp light streaks and light cones.
- More detailed characters: segmented limbs, face/hair/clothing detail, backpack, watch, helmet for bike rider.
- More detailed vehicles: sculpted bonnet/boot wedges, interior seats/dashboard/steering wheel, wheel arches/spokes, grille slats, lights, exhaust, mirrors and plates.
- New drivable/traffic rickshaw with canopy, bench, colourful back art and rider.
- Shop interiors visible through glass: shelves, counter, stock and warm lighting.
- Graphics presets: Low, Medium, High, Ultra, Experimental Extreme.
- LOD visibility ranges, building occluders with Godot occlusion culling, and distance streaming for trees/lamps.
- Existing gameplay preserved and smoke-tested: player movement, vehicle entry/driving, traffic, NPCs, missions, police, day/night and weather.

## Scenes ready

- `scenes/main.tscn` — complete playable city scene (procedurally assembled at runtime).
- Kandirpar market/plaza, Dharmasagar lake park and Tomchom Bridge are in the same open-world scene.
- No separate interior scenes yet; shop interiors are visible through storefront glass.

## Missing for genuine photorealism

- Licensed/original high-poly GLB models: Bangladeshi buildings, humans with skeletal animation, cars/bikes/CNG/buses/rickshaws, props and vegetation.
- Photo-scanned or hand-authored 1K/2K PBR texture sets with albedo, normal, roughness, AO and height maps.
- Motion-captured or professionally keyframed walk/run/idle/driving animations.
- Real interior scenes with enterable shops/homes, furniture and NPC routines.
- Larger streamed map chunks, navmesh, traffic-light logic and denser neighbourhoods.
- Audio: engine, horn, rain, market ambience, footsteps and dialogue voice.
- On-device FPS/memory profiling on Infinix NOTE 50S 5G.

## Important honesty note

Godot's Compatibility renderer is used for Android reach. It does not provide desktop-style SSR/SSAO/ray tracing. This branch uses PBR materials, sky reflections, fake wet-road reflections, contact shadows, glow, fog and instancing to approach a realistic look while staying playable. True GTA V-level photorealism needs the missing model/texture/animation pipeline above and cannot be produced by code alone.

## Dependencies / merge notes for ChatGPT

- Main changed file: `scripts/main.gd` (environment/asset generation plus quality presets).
- `project.godot`: occlusion culling enabled.
- No mission-system API changes. Existing functions and save format are preserved.
- Please do not edit the same sections of `scripts/main.gd` at the same time. Merge this branch first, then continue gameplay work on top.
- Smoke test: `godot --headless --path . -s tests/sim_test.gd` → `CUMILLA_SIM_OK`.

## Next XENO task

1. Split city/asset generation out of `scripts/main.gd` into separate scene/asset scripts to reduce merge conflicts.
2. Build enterable Kandirpar shop interior scene and Dharmasagar promenade detail pass.
3. Replace procedural character/vehicle visuals with original GLB assets as they are created/imported.
4. Profile High/Ultra/Extreme on Infinix NOTE 50S 5G and tune LOD/streaming distances.
