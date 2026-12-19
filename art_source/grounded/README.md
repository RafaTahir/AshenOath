# The grounded art workshop

Open [the fitting book](compare.html) locally to compare the old and new fits, motion, references and regional views. See the [production ledger](LEDGER.md) and the [level camera sheets](review/company-care.png). [baseline.json](baseline.json) maps all 129 prepared entries to 33 source bodies, illustrations, retained masters, materials, textures, rig and clip data. [ownership.json](ownership.json) is the fitted resource list with exclusive pack owners and native payload hashes. The application still selects the actor through its prepared record.

## Editing a body

The editable fits in [masters](masters/) are Blender 5.2 files. Start from a copy and keep the original. Look for the previous shape on an edited surface before changing the fitted key. Colour atlases used in these masters are packed. The offline rig reconstructs bind space for modelling. Godot owns the actual animation, sockets, blend shapes, material variants and story poses. In particular, a direct GLB export of a workshop master would discard later edits to the prepared scenes.

* C01 uses `anwen.py`, P01 uses `kael.py`, and the people use the individual designs in `court.py`, `fieldwork.py`, `rook.py`, `homespun.py` and `vargan.py`. `facial.py` and `outfit.py` retain the animated controls. Creature-specific silhouettes and articulation live in `wild.py`.
* `produce.py` reads the existing Godot bind arrays through `bind_body.py`. `loom.py` describes the extra fitted pieces. Make repeatable point edits in the relevant design using the original topology. Rebuilding replaces the working copies, so preserve any hand edits in a separate master and transfer their vertex changes to the design before running it again.
* `weave.gd` saves the fitted pieces. `wardrobe.gd` transfers existing shape-key costumes. `native_fit.py` checks the pinned native inputs and writes fitted scenes into scratch. `restore_story_grain.py` covers the earlier story material repair. Keep the old skins, vertex indexing, shape ordering, UVs and material slots. Review the in-game fit, including story variants, before adopting changes and updating both the prepared actor digests and the ownership list.
* `scripts/views/grounded_fit.gd` attaches the pieces at runtime. `story_wardrobe.gd` keeps story identity, `story_outfit.gd` selects clothing and `story_keepsake.gd` mounts the personal token. The equipment view owns Kael's swords, bow and quiver. `bowyer.py` uses his existing bow geometry. C01's staff remains a hand socket and the care performance borrows it temporarily.

## Review the delivered art

Use a complete checkout with Git history, 64-bit Python with the repository's Web decoder dependencies, and Godot 4.6.3. On Windows keep the checkout, tools, temporary files and profiles on D. Run from the repository root. Point `GODOT_BIN` at the console executable. Start a new empty work folder per release.

```powershell
$art = 'art_source/grounded'
$work = 'D:/Temp/AO-delivery-review'
python "$art/studio.py" --work $work --web web unpack
python "$art/studio.py" --work $work review close C01 P01 M13
python "$art/studio.py" --work $work review motion-cast C01 P01 M13
python "$art/studio.py" --work $work review motion-staff C01
python "$art/studio.py" --work $work district family quality tour company greyfen wychwood
python "$art/studio.py" --work $work district thresholds quality tour roads sites survey shoulders greyfen wychwood
python "$art/studio.py" --work $work district harness quality kit steps poses
python "$art/studio.py" --work $work district threshold quality terrain poses
python "$art/studio.py" --work $work review motion-meal C01 C11
$env:AO_STUDIO = $work
$blender = 'D:/Tools/blender-5.2.6-windows-x64/blender.exe'
& $blender --background --factory-startup --python-exit-code 1 --python "$art/kit_clearance.py" -- harness
& $blender --background --factory-startup --python-exit-code 1 --python "$art/kit_motion.py" -- harness threshold
```

Use a different label for each retained sequence. Omit the zone names for a full tour or split it into small sets. Run one viewer at a time. `motion` at the beginning of a review label selects the animation study. The staff study needs C01 alone. `tour company` and `tour roads sites` are separate passes. Use `select_frames.py` with the chronological company labels and then `make_index.ps1` to make the eight paired sheets for a full roster. The latest pair wins. The index differentiates live actors from models staged without triggering later encounters. Set `AO_STUDIO` to the work folder for the supporting Blender and Python tools. `kit_clearance.py` compares the six mounted equipment surfaces. `kit_motion.py` reconstructs live skinning and cloth shapes from the samples recorded with `poses`. Read `out/harness-wear.json` for intersections between the visible, stowed bow or quiver and the posed body. Additional labels use the same equipment mount, which also allows comparison against earlier movement samples. Mesh contact is sampled at frames, so this does not prove every possible pose clears. The meal study measures the closest sampled hand vertex in two poses against the food prop.

The viewer reads the Web manifest, checks the transport and decoded SHA-256 for each pack and checks each fitted resource against its expected owner. Source file bytes must match the ownership record. The Web codec can repack RSCC compression blocks. The viewer compares the size and SHA-256 of the complete decompressed Godot resource on both sides and rejects a second copy in any pack. It rejects unexpected pack overrides. Native Compatibility views have their own profile and run with all the decoded packs present. They do not measure browser transfer, streaming behaviour, frame rate, private memory, phone input or campaign correctness.

## Reconstruct from the shipping bind surfaces

The untouched starting release is the `web` directory in Git revision `0da9a58`. Its own release manifest identifies the earlier source `9045a6c`. Supply that directory from a read-only checkout on D. Do not restore it over the current release. The baseline alone lacks the four imported staff remaps, so the district comparison used the repairs described in the ledger. The studio permits its original stills and bind capture.

```powershell
$work = 'D:/Temp/AO-bind-capture'
$env:AO_STUDIO = $work
python "$art/studio.py" --work $work --web 'D:/Archive/0da9a58/web' --original unpack
python "$art/studio.py" --work $work inspect_cast
python "$art/studio.py" --work $work atlases
python "$art/studio.py" --work $work wardrobe capture P01 C03 C04 C05 C06 C07 C08 C09 C10 C11 C12
python "$art/studio.py" --work $work review original C01 P01
& 'D:/Tools/blender-5.2.6-windows-x64/blender.exe' --background --factory-startup --disable-autoexec --python-exit-code 7 --python "$art/produce.py" -- C01 P01
python "$art/studio.py" --work $work weave C01 P01
python "$art/studio.py" --work $work wardrobe return P01
```

Run `art_source/grounded/native_fit.py C01 P01` with Python from the Godot project directory. It uses NumPy and the retained `cast_portrait_fit` library. Use a D-drive profile for Blender and a D-drive temporary directory for all command-line tools. Compare the payloads in `$work/patch` with the known fits. The conversion does not replace the deployment. An individual asset can require additional steps for story geometry, such as garment-specific capture and restoration. The committed fits and their hashes are the production inputs. The original illustrations are tracked under `art_source/design_pack_v1`. Include this folder if using a sparse checkout.

## Districts and materials

`stonework.py` supplies the offline geometry routines. `steading.py`, `watershed.py`, `wildwood.py`, `millwright.py`, `causeway.py`, `citadel.py`, `oathwood.py` and `refuge.py` tie the forms to the actual village, wilderness, castle and community sites. `join.gd` writes the material-grouped arrays. `cuttings.gd`, `paving.gd` and `passage.gd` retain the edits to existing route and building geometry. Keep activity markers, the camera sweep and collision owners in the same local frame when changing a piece.

For local shelter, `tour survey` runs `shelter_survey.gd` against the prepared geometry. `light_survey.py` measures that geometry independently of collision. The Blender bake in `shelter_bake.py` samples the static sky above district points, and `visibility.gd` saves the small single-channel fields. This is an occlusion term. Direct lights, moving characters and state-dependent changes are still live. No fixed global lightmap is assumed across streaming regions or changing time. `rest_lines.py`, `hide_bake.py` and their Godot converters handle shared skin and hide relief.

## Publication boundary

This folder is outside the Godot project and the deployed Web root. The local comparison book does not call any external service. Keep editable masters and review files here. `tools/assemble_web_delivery.py` and `tools/grounded_delivery.py` operate on a clean source commit and assemble in an independent directory. The first conversion also moves later joinery out of the opening and restores the original staff imports. Run the normal export and binding safeguards on the result. Do not copy studio workspaces, loose patch overlays, decoded packs or review scripts into the deployed directory.
