# 3D art and asset handoff

## Render targets

Android uses Godot 4.8 GL Compatibility. Use the ACES tonemapper, one directional key at (-49°, -32°, 0°), energy 1.15, key #FFD5A3, and #B7D4FF at the royal gate. Use ambient color #FFE3C5 outdoors or #BED3FF at dusk, energy 0.77. Directional shadows use two splits, 44 m range, bias 0.04, normal bias 0.75. The orthographic camera is 11.7 m high with 7° downward tilt. Torches have 5 m range and no local shadow. Emissive window slits and low-cost rain, sparks, pennants and drifting birds provide motion. SDFGI, volumetric fog, SSR and bloom are off in the mobile preset.

For an optional PC Forward+ scene, use ACES exposure 1.0, white 6.0, 4096 directional shadows, 4 splits at 0.10 / 0.30 / 0.60, 54 m range and bias 0.035. Bake LightmapGI once fixed GLBs have UV2. Start with 0.15 m texels and two bounces, using static GI for walls and dynamic GI for characters. Disable SDFGI when using baked GI. A completely dynamic PC alternative uses SDFGI with four cascades and 0.3 m minimum cells. Start volumetric fog at density 0.012, albedo #A5B5CA and anisotropy 0.35. Use glow intensity 0.55 and bloom 0.07 only on bright emissives. Enable SSR only in water scenes, 32 steps, depth tolerance 0.15. These are proposed tuning values, not a measured PC configuration.

## Mesh pipeline

Keep Blender sources outside res://. Recommended folders under art are characters/hero, characters/guards, weapons, kit, materials and textures. Use one metre per Blender unit. Apply mesh rotation and scale, export glTF binary with +Y up, tangents, skin and baked animation actions. No cameras or lights in GLB. Import at scale 1 with generated LODs, tangents, shadow meshes, mipmaps and normal-map detection. Use inherited scenes for collisions so reimport does not erase them. Give props a convex hull or box. Static masonry may use a simplified trimesh. For characters use a separate capsule or box body and explicit hurt areas. Avoid triangle mesh collision for mobile rigid bodies.

Target hero height 1.72 m. Retarget external rigs via a SkeletonProfileHumanoid bone map. Map the actual right-hand bone to RightHand or set BoneAttachment3D.bone_name to its imported name. Keep in-place clips with no root translation, bake at 30 fps, retain loop points, and keep method tracks in the Godot wrapper. Mirror the visual child for left-facing poses without negative scale on collision bodies. Replace the current billboards and single-hand rig only when the complete rig and animations have been validated.

Use sRGB albedo without baked shadows. Pack linear occlusion, roughness and metallic in RGB. Use OpenGL tangent normals with +Y green. In StandardMaterial3D start normal scale at 0.7. Use roughness 0.83 and metallic 0 for cloth, 0.62 and 0 for leather, 0.8 and 0 for stone, 0.32 and 0.9 for exposed steel. Keep skin roughness near 0.56. The optional character.gdshader accepts the three maps. The pennant cloth.gdshader uses UV.x as a pin mask, zero at the pole. Repaint this mask for clothing before attaching it to a full rig.

## Meshy / Tripo / Blender prompts

Append this production brief to each item. Generate one isolated original asset, stylized realism for a Sudanese side-view action platformer, strong profile at 90 pixels tall, warm hand-painted color accents, coherent physically based surfaces, no baked lighting, no ground, no text, no logos. Real-world metre scale. Clean manifold silhouette, no accidental interior geometry, consistent normals and edge loops. UV0 non-overlapping with padding, optional UV2 for static lighting. Export GLB with albedo, OpenGL normal and packed ORM. Retopologize and inspect in Blender before engine import. Budget counts are triangles at LOD0, not quads.

|Asset|Prompt|Triangles / texture|
|---|---|---|
|Bronze scimitar|1.2 m single-edged curved blade, clipped crescent point, hammered bronze spine, black leather handle, small Nubian lozenge inlay, compact guard. Local origin at grip center. Blade points +Y, flat side toward +Z. Separate cutting edge for warm trail.|1100 / 512|
|Iron broadsword|1.32 m straight heavy dark iron sword, broad fuller, stepped squared guard with copper ends, oxblood grip, worn bevels. Keep the blade thickness readable. Local grip pivot, +Y blade and +Z face.|1600 / 1024|
|Ancient royal blade|1.42 m ceremonial leaf-shaped steel blade, split gold pommel, luminous turquoise inset along the fuller, three discrete diamond seals for charge feedback, separate emission mask, no floating FX. Grip origin, +Y blade and +Z face.|2200 / 1024|
|Spiked vanguard|Adult male warrior with a wide silhouette, deep umber skin, short gray beard, weathered blue iron cap with three clearly separated blunt spikes, green layered tunic, leather shoulder plates and sandals. Neutral A-pose, empty open hands, feet apart, separate helmet, no weapon fused to fingers.|11500 / 1024|
|Shield captain|Broad adult defender, square jaw, purple wrapped cloth beneath bronze lamellar armor, indigo sash and ivory trim. Neutral A-pose with both wrists clear. Separate circular shield, four embossed bronze segments, hand pivot and simplified collision proxy.|13500 including shield / 1024|
|Royal duelist|Lean adult guard with high cheekbones and close-cropped hair, red and cobalt half-cloak pinned at shoulder, brass forearm guards, narrow ridged helmet, light boots. T-pose, elbows straight, open hands, symmetrical bind skeleton, separate cloak and sword socket.|12500 / 1024|
|Gate arch|Weathered Nubian sandstone portal, 4 m span, 5 m height, 1 m depth, stepped lintel and shallow repeating diamond relief. Floor-center origin, 1 m grid, clean open passage, separate collision boxes.|2200 / shared 2048 atlas|
|Pillar|1 × 4 × 1 m tapered column, contrasting top and base courses, recessed narrow bands, pivot bottom center, 90° rotation compatible.|850 / shared atlas|
|Platform|2 × 1 × 2 m worn sandstone slab, perfectly level collision top, ochre rim visible from side, matching seams and optional cracked variant. Pivot top center.|420 / shared atlas|
|Torch|0.5 × 1 × 0.5 m wall brazier with hammered copper cup, soot and charcoal, small separate emissive core, attachment pivot on rear face, no baked flame.|650 / 512|
|Spikes|1 × 0.55 × 1 m iron trap with three readable triangular spikes, vermilion warning stripe, level pivot at base, separate moving head, simple damage box.|360 / 512|

Hero budget 16–22k triangles, boss 18–24k. Use at most four bone weights per vertex. Aim for 50% and 20% LODs, under 180k visible triangles and under 130 draw calls before effects on a midrange phone. Treat 16.67 ms at 60 fps as a profiling target. Measure Android GPU and CPU separately with six guards, torch lighting and impacts. Reduce local lights, material count, shadow distance and overdraw before lowering control sampling.

Reference links: [Godot renderer comparison](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) and [Godot 3D import formats](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html).
