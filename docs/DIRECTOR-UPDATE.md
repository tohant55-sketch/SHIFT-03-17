# Director / Night Shift update
## Gameplay
- M opens a pausing schematic map (building and grounds) using StationLayout and WeatherPost positions, actual door lock state and player heading. No enemy markers or hidden clues.
- HUD: concise actionable objective from story flags, current room and chapter clock, battery status, compact/hidden mode, optional FPS and center dot. Radio and dialogue captions have a separate contrast background. Interaction prompt moves away from subtitles.
- 13 Russian lines spoken by Maxim, triggered once by chapters and discoveries. Radio preempts personal speech; optional switch for personal speech and subtitles. The familiar Unknown voice deliberately matches Maxim's underlying speaker. New speech is synthesized (not human performance). Eight radio/tape clips were re-rendered with wider speech bandwidth and variable pacing. Archive tape B retains its earlier recording.
- Pause context shows chapter clock and current goal; settings grouped by display, controls, sound, interface. Optional TAA/FXAA/off, adjustable subtitle size, optional hand motion, FPS/reticle and HUD density.
## Visual assets
- Photogrammetric CC0 surfaces from Poly Haven: [rough_linen](https://polyhaven.com/a/rough_linen), [brown_leather](https://polyhaven.com/a/brown_leather), [square_tiled_wall](https://polyhaven.com/a/square_tiled_wall), [concrete_floor_worn_001](https://polyhaven.com/a/concrete_floor_worn_001); color, normal and roughness maps. Anisotropic filtering and triplanar projection preserve detail.
- CC0 meshes: [throw_pillows_01](https://polyhaven.com/a/throw_pillows_01), [plastic_thermos](https://polyhaven.com/a/plastic_thermos), [korean_fire_extinguisher_01](https://polyhaven.com/a/korean_fire_extinguisher_01). Original collision layout is unchanged. The glove uses new cloth and leather PBR materials, pose/motion improvements; its original mesh is not a scanned human hand.
- Voice: Piper Dmitri CC0 dataset, Denis CC0 dataset, Natasha/SOVA CC BY 4.0 as credited in IMMERSION-UPDATE.md. Model weights are not shipped.
- No exact game or interface recreation; map and interactions derive from this project's original layout.
