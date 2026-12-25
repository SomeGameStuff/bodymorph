# Rabbitform Moon Mark

![Preview of the mark between casts and with temporary stars](MoonRabbit-preview.png)

The existing Moon Mark points at `rabbit_moon_mark.dds`. Keeping this path lets earlier saves use the new tattoo. The temporary Rabbit Hip Mark now points at `rabbit_hip_stars.dds`. Both live under `Textures/Actors/Character/slavetats/BodymorphAlterations`. If a save still uses the old SlaveTats catalog, refresh the tattoo list once in SlaveTats. No form reset is needed.

The preview uses the converted DDS data and the two NEFARAM 3BA weight meshes on a flat color swatch. It approximates the tier 1 opacity. Lighting, skin, morphs, and tattoos in other slots can change how it looks in game.

Run `assets/Generate-MoonRabbit.ps1 -Texconv <path-to-texconv.exe>` under Windows PowerShell to rebuild both BC7 textures. The generator takes the alpha from `MoonRabbit.png`, applies the ink color, and places the art on the outer upper thigh. The stars are a separate procedural layer.

## Artwork

The source illustration was created with the built-in image generation tool using a transparent background and the following prompt.

> A single isolated, beautifully designed black ink tattoo flash motif, on a truly transparent alpha background. A recognizable minimalist moon rabbit, facing straight toward viewer. One small front-facing hare head with two VERY long expressive upright rabbit ears, one leaning outward gracefully with a gently folded tip, inner ear slits cut out in negative space. Short cheek tufts, tapered almond eye cutouts and small delicate nose. Its chin nests in the upward-facing crescent of a slim moon. Two tiny four-point diamond star sparks off the cheeks. Ears dominate the motif, roughly 60% of total height. High-end dark fantasy RPG heraldic tattoo, elegant and bold, flat solid BLACK graphic with large clear transparent cutouts, thick tapered brush curves, clean smooth silhouettes. Design must read when reduced to only 70 pixels high. Approximately 4:5 aspect ratio centered in square canvas, generous transparent margin. Everything is black ink or transparent. No skin, no person, no fur rendering, no rabbit body, no gray or white areas, no lettering, no gradients, no shading, no mockup, no border.
