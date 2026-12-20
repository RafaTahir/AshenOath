# Grounded realism production ledger

## Release contract

Source and rollback point `0da9a5826823230be7099c6d1155dd3390dead7b`. Work stays on the D drive in the AO-Web checkout, branch `codex/grounded-realism`. No external art or paid tools. All model changes start from the existing Ashen Oath library, its original illustrations, and the shipped prepared scene topology. Godot 4.6.3 Compatibility is the visual authority. Renderer checks are isolated from player saves. User gameplay and iPhone acceptance remain separate.

The working limits are below 180 MiB for every deployed file together and below 60 MiB for a new game with either material set. Count both manifests. The starting package is 178,138,757 bytes. Opening downloads are 59,266,966 and 62,037,093 bytes. Preserve the novel, all routes, character IDs, story poses and combat windows.

[Open the local fitting book](compare.html) · [Editing and review](README.md) · [Study results](review/inspection.json) · [Web package identity](../../web/release_manifest.json)

## Milestones

| Stage | Status | Evidence and work remaining |
|---|---|---|
| 0. Recover source | Mapped | All 5,407 shipped entries decoded. All 129 role mappings resolve to 33 distinct prepared bodies with identical decoded mesh resources in Git. See [inventory](baseline.json) and the comparison sheets. |
| 1. Anwen | Fitted and viewed in Greyfen | [Before](review/original-C01.png) and [current fit](review/stitch-C01.png). Pinning, lids, collar, wrap and supported staff. A faint colour seam persists on her throat. |
| 2. Kael | Revised twice and seen in play | [Before](review/original-P01.png) and [current fit](review/stridecoat-P01.png). Face, gambeson, travelling mantle and harness. Two alternate scenes retained. |
| 3. Greyfen | Reviewed | [Bridge](review/handloom-bridge.png), [inside](review/handloom-room.png), [street](review/fern-greyfen_south.png). Follow camera and both benchmark actors in the active district. |
| 4. Human cast | Fitted | Eleven other human designs. Named and alternative looks inherit the compatible skin, fittings and original animations. See the eight paired camera sheets in 10a. |
| 5. Creatures | Fitted | All twenty including M02. Neutral views and motion sheets for each. Gated actors use labelled, staged copies of their prepared bodies in the isolated district. |
| 6. Movement | Implemented and sampled | Analogue steering, facing, stride, leg contact, actions and camera. [Lateral](review/stride-lateral.png), [aim](review/stride-aim.png), [heavy](review/stride-heavy.png). |
| 7. Performance | Implemented and sampled | Motion samples for all 33. [Tor](review/motion-crust-C04.png), [Rook](review/motion-crust-C02.png). Wound and relationship triggers remain independent. |
| 8. Places | Built and inspected | Six regions and both community routes. [Wood](review/fern-wychwood_clues.png), [orchard](review/grist2-burned_farmstead_orchard.png), [road](review/grist2-marsh_crossing_walk.png), [archives](review/crown2-record_hall_through.png), [grove](review/hazel-hart_glade_oath.png). Road and orchard clearance reviewed in 10b. |
| 9. Materials and atmosphere | Implemented | Surface, light, contact and environmental motion. [Firelight and smoke](review/hazel-arrival.png). Steel strike, Oathfire and staff contacts reviewed. |
| 10. Integration | Internally inspected | 33 bodies and 15 districts in 10a–d. The separate release commit records the packaged sizes and identity. User gameplay, iPhone and art signoff remain open. |

## Method

The original Blender files precede several edits to the native prepared geometry. Preserve them. Match each GLB and its source master to the actual packed surfaces, skin binding order, outfit and animation resources. Retain the original transforms. Document visual limitations against the illustrations even when the files compile. Never use the presence of a file or a neutral pose as evidence of in-game acceptance.

### Keeper fitting

The shipped body is the sculpt base. Blender 5.2.6 saves the previous positions as a shape key on each edited surface. The Godot skin, UV charts, texture identity and animation tracks remain authoritative. The keeper’s loose locks and braid replace the previous keeper groom at its existing resource path. The linen and wrap use the existing body fitting path. A legacy neck UV sampled shirt piping. The small neck panels now sample unmarked skin from the same atlas. The ash staff already has its hand and story owners, so no duplicate staff was attached. The knot, lower garment and posture were checked at both sampled walk phases. Close-up hair is still sculpted in locks. Fine isolated wisps can alias.

Editable masters live in `masters/`. Offline scale and joint landmarks are for fitting. Only the prepared resources in [the ownership record](ownership.json) enter the actor packs. First and final art sheets are isolated Godot captures under the same camera. In-world equipment, actual camera and control remain separate checks.

### Kael and first district inspection

Kael has no separate illustrated sheet in the supplied set. Body and facial planes use his retained identity in the other travellers’ visual language. The beard shell clips to the face triangles and their weights. The cloak retains all seven shape controls, Harl’s bell ties and the original cloth. The lifted hair retains both weather and turn shapes. Each original texture is embedded once. The player still has a stylized silhouette and large locks.

On the stock package the isolated level viewer stopped preparing Greyfen because the staff’s four PNG import pairs were absent. The comparison baseline includes only that dependency repair. All four original pixel arrays matched the 256 by 256 lossless imports. This also exposed a broken bundled shader slot on carried arrow fletching and a story-change callback reading a Dictionary method as a key. Rebuilt the existing fletching using the shared root shader. Corrected the ring and relief callback paths. Full game review remains pending.

### District review • restored story materials

A Compatibility camera from Greyfen threw an empty texture error on Bram’s purse while Wychwood prepared. Examining the actual archived material records found ten meshes with 22 PortableCompressedTexture2D entries missing the _data buffer. Recovered the original fabric, hand, skin, hair, hide, wood and stone maps from the project artists’ own recipes and the existing Sella porch atlas. Patched those exact subresources and their offsets, retaining all blend shapes, socket metadata, cloth and scene timing. Includes the Anwen and Sella forearm contact, Mira’s lamp, Bera’s headcloth and board, Harl’s shoe memory and Kael’s open pack. No change to story flags, save keys or rewards.

Godot 4.6.3 Compatibility loaded all ten corrected scenes’ meshes, read back 26 nonempty portable images including the 22 restored maps, and raised no texture errors in the isolated review. See grain_review.gd, porch_ink.gd and restore_story_grain.py. User acceptance pending. Next work covers Greyfen composition and performance of the other 31 bodies.

## 03  Greyfen in the game camera

Fitted continuous side walls, timber frame, gable returns, roof courses, sills, foundations, interior racks, the forge, the keeper's table and arch, folded privacy linen, vegetation, bridge and waterline. The west cottage and its counterpart retain the real operational door leaves. The knock-only houses retain their existing interactions. The three ceramic measures project the saved puzzle quantities. Moved the drying rack out of the interior aisle. Kept the authored interaction anchors, collision and road topology. Corrected shared arch orientation and scaling, tree alpha and weather, celestial direction, and the opaque rectangular Quality wet patches and drag marks. Ground details use baked vertex shading. See steading.py and stonework.py with join.gd for the nine assembled meshes.

Godot 4.6.3 Compatibility, actual opening level with isolated user profile, original, Balanced and Quality. See review/original-shrine, handloom-shrine, handloom-bridge, handloom-room, handloom-word and handloom-dusk. The diagnostic hand camera identified a flatbread projecting away from the raised hand. Carry into 07 along with contact and attention. Hot highlights on linen, red bushes and the far gate still need the regional and lighting passes. Slowest Quality warmup and a single all-packs process sample of ~662 MiB private are internal diagnostics only. Neither the startup nor memory target has been established. No production publication or personal phone acceptance.

## 04A  Tor, Toma and Rook

Three new editable masters, three prepared scenes and nine additional rig fittings including Tor's forge apron, his clipped beard, filings, healed cheek, the poses at the yew and Evin's plant and Toma's swept forelock. The updated transfer also carries Kael's glove and shirt finish to the unposed hand examination. Tor has a wrapped split apron, forged rings, rolled sleeves and a broad soot-darkened face. Toma has a long broken fringe, freckles, field vest, canvas seed bag and patched leg wraps. Rook has a half smile, black curls, wool cap, open lapels, messenger bag and a brass-ended lead. The unchanged trade and story sockets remain the runtime owners.

Blender portraits and Godot 4.6.3 front, side, three-quarter, back and walking sheets are in review. Tor also appears at the forge in handloom-blacksmith.png. The earlier cheek shell and uncorrected work apron proved incompatible in motion. They have been fit in bind space with the original skin and shader. Rook still shows some fine brown edges at the sleeve and these remain stylized faces. Pending full movement review in 06-07 and user review. Five bodies integrated, 28 to go.

## 04B  Mira, Nessa and Elna

Mira has a longer chin, deeper cheeks, dark crown waves, a refitted braid and stillroom apron, copper sleeves, herbs and moss skirt. Nessa's slimmer jaw, auburn braids, tucked kerchief, apron pocket, double cuffs and laced indigo bodice keep the freckles and flour. Elna has a lengthened nose, drawn eyes and cheeks, swept grey nape, heather dress and re-folded shawl with original clasp. See the original, fitted and Blender sheets in review.

The first gait sheet showed an elbow band moving with Nessa's chest and a fold crossing the pocket. Moved the band to the arm surface, reshaped the underlying yokes and lifted the front panel and pocket. The joint now follows the sleeve and the larger red patch no longer breaks through at this stride. Small hem, lining and neckline overlaps and graphic hair ridges remain. Other walking phases and combat poses have not been adjudicated by these sheets. Eight bodies integrated, 25 left. No release or user acceptance.

## 04C  The two sides of the crossing

Nera wears a high rust cowl, indigo coat with weighted split tails, hand wraps, swept hair and a storm lantern. Her saved rope, mended sleeve, scar and belt strip have separate owners. Senn has a longer, weathered face, broken salt hair, stubble and an officer's long coat with gorget over the original mail. His grey-eye shader, real ribbon and hand remain separate. Retained the physical hand props and the rope's contact markers. The windward side of the collars and Senn's swept locks still read quite sharply up close. Normal and walking poses rendered in Godot with the story fittings and the Blender portraits retained separately.

During integration, the first Nera scar export lost the portable normal and surface buffers, and Elna's shared Bera variant could overwrite the repaired textile. Retain the buffers at conversion and reapply that portrait over the mended material. Subsequent Godot review loaded the fittings cleanly and checked all 26 grain images again. Ten integrated bodies, 23 left. User acceptance pending.

## 04D  The court of Vargan

Edric's beard follows the jaw and the oxblood coat opens onto the standing stock, seal and waistcoat. Vale's silver curls, drawn eye line and layered indigo and flax preserve her ink, sleeve tear and the two pen removal keys. Merrow's bare scalp belongs to the retained head. His receding side waves, heavy mouth, wide rounded jacket, counting cuffs, worn keys and tally are independent of his existing story contacts. The first curls left open gaps, which the new nape fit closes. Edric's shorter former sleeves and Vale's skirt initially broke the upper garment at a long stride. Fit the layers again and rendered each through Godot. Some intersecting hems, sharp beard edges and simplified hands remain. Review gameplay later in the integrated pass.

All 13 human bodies now have source, export, role ownership and neutral Blender and Godot evidence. The Blender portraits are shape previews. White shader-only details in that view, including the reading brow, use the original shader and alpha in the Godot sheets. These are stylized results. 20 creatures and the shared performance, regional and delivery work remain.

## 05A  Wychwood, the old powers and the great flyers

The body count includes the Stalker. Its original hide, the Ghoulkin's cuts, Raider's token and woad, Brute's tusks and the Bog Wretch's responsive amber still belong to the prepared actors. Shoulder and grip weights, claw, jaw and neck outlines, and species-specific hands now differ in the bind geometry. Reworked pinched forearms, ledged belly and exposed eye pieces after the first renders.

Burial linen and shield are fitted to the Gravebound Knight. The Bell-Eater's bell has load-bearing straps and chain lugs, and Rootbound has a torn trunk over the retained heartwood. The Hart's ribs share a smooth lighting field across UV seams. Its winter ruff and new tines were repositioned against the deformed skin. Ashwing has a separate hooked upper beak and a mobile lower jaw. Hearthscale's mouth strip follows the curve of the cheek between stone scales. Glassmoth's veins use the elevated membrane and its original wing bones.

Before, fitted and Blender sheets for 12 creatures are in review. The isolated graphical viewer exited early once during M05 and reported ObjectDB and allocator cleanup errors. The M05, M07 and M13 rerun finished normally, as did the later fitted sheets. Some extended snouts, tails and large weapons are cropped by portrait or oblique reference cameras. The Hart's coat, plate edges, hair, long claws and faces are still stylized and lower detail than the paintings. Walking snapshots are not action or encounter signoff.

25 of 33 bodies now have editable sources, native fittings, ownership and isolated visual evidence. Eight creatures remain. No user acceptance or deployment.

## 05B · Marsh life, shells and gliders

Eight remaining bodies and two costume corrections are fitted and exported. The full roster includes the Stalker, the twentieth species missing from the family list. Retained the articulated paddles, fins, tentacles and throat chambers and fitted new surface pieces to their existing weights. Reversed the inward-facing Inkblind valves, reshaped the foot of the Cairn Mother to meet her shell, and joined the line beneath the Reed Choir's sacs after inspecting the walking pose. Changed camera centering to keep large tails visible. Retained the Knight's original shield and Hearthscale's wing roots.

The review directory pairs original and fitted four-angle Godot sheets with posed views and Blender studies. These are isolated inspections. Cairn Mother in particular still needs distance control for her ridged shell. Unusual mouths and eyes use the existing joints and lack the independent expression range of a human face. Level performance, motion checks and user approval are still open.

## 06 · Locomotion, combat and shoulder camera

The prepared actor compiler now samples 106 gait clips from the 33 bodies. The 129 entries contain real stance phases and skeleton-space stride distance. Repeated cycles, right and left direction changes and discontinuous clip endpoints are handled explicitly. Wing, shell and fin travel without a measured pad never generates a false footfall. The same graph owns gait, contacts and time scaling. The solver corrects the sole and tilt on the existing support layer, with bounded lateral pinning and hip reach. Perspective changes keep one shoulder and the existing swept probe. Contact and recovery still use the original damage windows.

Isolated Compatibility sessions in Greyfen used the actual controller, virtual axes, hand and blade attachments, camera and full outfit. The first Balanced trace caught two adjacent left taps in acceleration and a whole-body parry outliving guard. Both were corrected. A Quality repeat recorded 0.986 m/s at 29%, 2.584 at 76%, 5.30 sprint, a turn through 166 degrees by the sixth sampled beat, a stop, 1.632 left strafe, 2.210 backward guard, a peak landing response of 0.809, dodge, sword, two attacks with 17 sampled blade segments and an aimed 0.714 m/s right strafe. See review/kael-in-greyfen.txt and the stride frames. No authored damage, economy or stamina cost changed.

These are sampled poses. The underlying sideways and reverse clips still limit the maximum matching speed at sprint, and close-packed back gear can overlap in projection. The winged rigs use their retained motion. Actual iPhone ergonomics and overall performance are open.

## 07. Attention, grip and weight

The game still owns gesture timing, work schedules, dialogue, suspensions, injuries and restoration. Animated lids follow the eyes, neck motion shares a directed glance and the gaze sign follows the actual source front. A seated pose places feet on the floor and hands above the garment. Seated native clips have priority. Fallback greetings and the keeper's raised left hand leave authored waves, dialogue and wounds in charge. A scored loaf and iron-bound pot now follow the measured hand frame and the other arm supports them when free.

The motion viewer sampled 20,181 skinned points over 33 bodies. It detected deformation on walking, running or the species travel equivalent and return after a terminal interruption. The stance clock held during suspension. The twelve named people with existing meal records retained primary palm anchors within 0.000001 m. This is a socket calculation, not a claim of finger contact on every frame. Individual records and sheets are in review/pose-samples.json and review/motion-*.png. Earlier motion0-C01 and motion-rest-C11 show the open robe and dark hem bleed that led to a second fit. New C01 stockings follow the matching female rig. The 156 inner facing vertices on each of the C03 and C11 garments now bend with the outer cloth. The motion-rest2 sheets show seven seated, greeting and resumed performances. Cloth remains skinned. Minor intersections in fast strides, at the belt and beneath the shoulder wrap remain possible.

The 45 changed game scripts compiled against the mounted native packs. The architecture diagnostics on the affected scripts fell from nine on 0da9a58 to zero, with no new baseline. The full starting checkout had 955 diagnostics. The unrelated remainder is still outstanding.

## 08. Landscape baseline

The isolated tour covers the 15 physical destinations including Lantern Reach and Hearthward, 16 connector pairs in total. It uses loaded actors and real collision from the native release. It requests zones through the coordinator without a campaign playthrough. The prior pack needed the four staff textures, fletching shader repair and two state callbacks. Its Wychwood purse still raised a null texture error. The material restoration in abeb5bf must be checked in context. All 1,280 centre-line probes returned support without a tall obstacle. See review/base-sectors.json. This is a baseline for placement and does not certify streaming latency or story access.

## 08a. The valley to the Long Road

The native viewer now sees the rooted forest stands, copper hazel arch, retired sign duplicates, worked oak at the shed, the mill's rebuilt wheel bay, burnt orchard, crossing ponds and Senn's checkpoint. The wheeled sluice, wage records, pinned worker and ladder have separate owners. Approaches and rescue work are untouched by scenery. A 48 cm platform supports the grain hopper. The ramp moved off Tor's rescue station. Measured along its centre it rises from 0.002 through 0.240 and 0.477 to 0.480 m at the inside landing. The shutter and worktop collide independently so work orders cannot see through the back wall. Camera-only roof clearance preserves the wage desk view.

Review includes land0, grist for Wychwood, grist2 for the farm, pools and gate, and grist4 for Deep Wood and the mill. The initial mill run found updates to a detached race material, now guarded. Grist3 got stuck on a paused camera and was rejected. Grist4 records health changes between angles, restores health between shots in the isolated viewer and treats a paused tour as an error. Its six directed connector strips returned support on all 240 samples and no obstruction on the centre lines. Supervised and restitution both ran the wheel and sluice, closure stopped both, the axle stayed concentric. No state grants or campaign saves are produced for the art. Grist2 reported an ObjectDB warning after the Bandit Road prewarm. Grist4 ended cleanly. Startup and memory figures in this studio are not Web benchmarks.

The opening shrine now uses the very same arch vertices and brick finish without the original OBJ wood load. The four deferred models and three wood finishes keep their import paths. The birch run with those fourteen files removed from opening and no joinery/masonry mount got through six zones and 640 centre samples with no texture fault. The final delivery must still test the reassigned pack and real mounts. Material work remains on the harsh road glare, green cast, blank ground, prominent notices and unconvincing distant cuts.

## 08b. The Crown and the record

The outer works gain wall returns, recessed archways and timber supports, a fitted portcullis and grouped masonry. The court and the two halls use new ribs, banners and carved structures on existing materials. The former solid north archive wall now has two built openings to match the roads. The western dividing wall now has two passable doorways and the two cabinets clear them. For the authored record entrance the existing animated hinge now owns only the oak door. The roof was in its surface too and stays fixed.

In the first crown review, the view at the court to record hall boundary was still closed even after the collider opened. Compare crown and crown2. In crown2 both road thresholds, both archive exits and both side passages passed the Kael capsule sweep. Both deliberately solid sections stopped it. The court roof and adjoining wings stayed in place. Native cameras covered all four sectors across these two reviews with no script or resource errors. These are route, fit and light inspections, not completion of the court quest. Ground and torch glare need the shared material pass.

## 08c. Memory grove, reclaimed crossings and the returning road

Hart Glade and the ruins have a shared rooted threshold and an older stone vocabulary. Two spans stand and the fallen piers, choir walls and masonry have real collision around the open centre. The pier and wall stopped Kael's capsule. Two spans and the landing passage let it through. Lantern Reach and Hearthward keep their distinct endgame sites, visitors and services. The shelter and its dock leave the arrival and work sites accessible.

The first traversal survey found solid-looking crowns, banks and distant trees inside approach lines where the road physics itself was sound. Narrow cuts in the authored meshes and changes to their source builders retain the textures and remove the overlap. Compare the Ruins and Lantern Reach roads in grove and greenway. Keep the story gates. An arrival anchor is no longer the resting place for Mira's stock, Rook's supplies or a trail prop. Compare Greyfen's north road in cause and greenway. The camera looking east could settle inside the forge roof. Its six surfaces now register for camera clearance. Check that shot in the next pass.

[Collision survey](review/roads.json) combines the full cause circuit with the greenway follow-up for the four changed sites. 32 directions across 15 locations, including the two additional community connections. All 1,280 samples found support, with zero recorded gaps or route obstructions. A separate view-space and triangle survey retained the translucent ground fog and the intentional trail evidence beside two of the approaches. The first full circuit emitted a stock ObjectDB warning on exit. The later four-area circuit with verbose shutdown reported an unclaimed process_frame name. These viewer runs use the coordinator with mounted packs in an isolated profile. They do not measure network travel or campaign gate behaviour.

The static scenery survey and Blender visibility bake sit beside the carpentry files. They produce a single ground field per physical site for the next lighting pass. No sun position, door movement, actors, live clues, moving cogs or player decisions are stored in those fields.

## 09a. Daylight under the eaves

Blender 5.2.6 computed 56 sky directions above each 25 cm sample of the permanent scenery, separate from the changing sun. Fifteen R8 fields, each 224 x 224 with seven additional mip levels, reloaded byte for byte in Godot. Their only holders at runtime are the materials on the local ground receivers. The two shared shader programs retain native albedo and, on Quality, detail normals and the occlusion and roughness channels. More distant soil has broad mineral variation. Wood, plaster and stone have softer reflected highlights. This is static diffuse visibility and vertex contact, not a claim of full indirect lighting. A world-space LightmapGI atlas would not follow changing work sites or the movable prepared sectors.

The director alone applies the independent shadow control. Quiet fires have dressed baskets, light tied to the actual moving flame and reduced-motion support. The flame can go out without removing its holder. Covered windows, house shadows and night ambience remain separate. The four-sector linden inspection showed the previously lost camera looking past the forge again. It also exposed reverse winding in Greyfen's east-west paving. The factory now respects both axes. Godot found 208 inverted faces and rebuilt them, keeping all non-index attributes identical, with 272 northbound faces unchanged. Compare linden and fern at the bridge and on the castle road.

In the same review, plain bars stood in for exposed roots and wet ground in Wychwood. The fern follow-up shows organic wet patches, forked roots and fitted iron torch baskets. All 86 runtime scripts compiled and both sectors were loaded with no reported script, resource or shader errors. Remaining first impressions to address include the unframed board backs, road stove, ruler-straight cart grooves and the unlit side aisles of the hall.

### 09b. The first street and the clerk's hall

Replaced the exposed board backs with a pegged, roofed surface and pinned sealed pages, and the improvised work tables with trestles and fitted boards. The sideboard, kitchen and road crew fit their existing approach points. The wheel tracks are interrupted, stony depressions instead of straight black bars. The clerk's aisle and work floor no longer compete for the same plane. Fixed side lamps provide warm pools along the shelves.

In the isolated Quality camera run `pannier` the first street, both sides of the market, four Greyfen approaches, hall desk, shelves and both hall approaches were photographed. The trip reported no faults. A sporadic ObjectDB warning appeared at viewer shutdown and is retained for the verbose review. The photos also expose a difference in material resolution between fitted joinery and some neighbouring stock stalls.

### Benchmark return after the regional lighting changes

The closer cameras exposed two finish issues. Anwen's gaze sat inside her eyelid apertures and the throat charts carried different amounts of red. Her revised keeper3 body moves the eye surfaces out by 1.24 mm each, lowers the upper lids, narrows the lower jaw, keeps the cheek mass and mixes the UV boundary values using the original head atlas. New loose temple sections and more silver around the part complement the low pinned hair. Her profile still shows the edge of a chart in hard light. The cloth and hair remain more graphic than the painted portrait.

Kael's throat showed daylight between the folded collars and his undershirt. A fitted gambeson with moving clavicle weights now closes that opening. The cast brass tongue fits the original cloak's moving strap and toggle. The hairline and brow have a less uniform edge. Compare the fitted and keeper3 sheets and Blender portraits. Coarse curls, the beard's sharp cheek edge and occasional clipping on extended arms remain visible. The new editable files replace only this pass's masters. Earlier iterations are in cbb4109 and 3e5bedf.

### 09c. Domestic light, tracks and approaches

Ember and smoke origins follow the actual occupied chimney mouths. The new fine leaf edge applies to decorative shrubs, keeping harvest and quest colours intact. The Hartland pool and domestic Greyfen views in hazel show the results. Valley wheel tracks now keep their soil grain. The two belfries at the Greyfen and Wychwood join stand outside the road axis, retaining the long sightline. Ironlace shows the road and house framing from the game camera. The fires are deliberately modest and distance limited. There is no volumetric smoke simulation.

### 09d. Skin, equipment, work and the north road

The [neutral comparisons](review/fitted-cast/) cover all 33 bodies in the same Godot setup as the original sheets. The illustrated animals and named people guided the revisions. Kael is the exception without a separate illustration. His fitting uses the travelling cast for comparison. The new normal detail is baked once from the retained face UV layout. Anwen keeps her individual normal map. A 192 by 192 relief tile from the existing forest floor and wet mud provides surface variation for leather, worn cloth, metal and creature tissue. The material keeps eye, tooth, wing and role accents. An early version mottled the pale cloth and armour too strongly. The final shader gives the weave and the original colour more weight.

Four close-ups prompted further fitting. Senn now has a continuous steel breast, underlying quilting, a broader sleeve head and the original cut ribbon. The razor stain remains a state-driven option. The Silt-Maw has an inset pair of nostrils, new UV placements inside its existing atlas patches and two continuous lip surfaces bound to head and jaw. Kael has a lined jerkin, lifted strap, separate cuff elevations and a leather loop on the original hip ring. Anwen's previous calf weights pulled her robe across the boot during a long stride. The revised back sweep is shaped and weighted around the calf. Compare [prior sprint](review/motion-C01.png) with [new stride](review/fitted-cast/motion3-C01.png). The four [repeat motion observations](review/fitted-cast/rechecks.json) sampled 3,575 moving skin points including interruption and return. The robe and cloak remain skinned cloth with authored folds. At very wide strides the hem still stretches. Hair locks, facial creases, the join below Anwen's ear and the rim of Kael's beard can look angular in close view.

The camera survey caught the high mitre in front of the road and vegetation hidden under it. [Previous](review/anvil-frames.png) and [revised](review/patina-frames.png) show the lower shoulder, exposed stones and two wheel tracks following the same curve as the supported path. The revised collision and visible bank share a surface. No road gate, connection or destination was changed. The Wychwood deadfall, creature orientation and placement adjustments leave the wildlife and the work reach in the same encounter. These isolated visual checks use the live construction and camera code with studio access to each region. They do not exercise the download queue or play the campaign.

### 09e. Steel and Oathfire in Greyfen

A single feathered strip now follows successive samples of the moving blade. Compare the [first attempt](review/patina-contact.png) with the [revised strike](review/load1-contact.png). The isolated camera supplies a metal impact during a real light attack, allowing the highlight and debris to be inspected at the same phase. The hilt and tip published for six samples differed from their corresponding presentation positions by under one micrometre each. This inspects alignment, not hit adjudication. Contact shards use the supplied material and normal. A shared rim follows the supported floor instead of drawing a solid disc at a fixed world height.

The existing [charge](review/load1-charge.png) reached 0.741 of full capacity in the sample and [released](review/load1-cast.png) over 12 metres. The three comparison shots show the [reduced flash cue](review/load1-quiet.png), [economy](review/load1-economy.png) and [full effect](review/load1-bright.png). Active beams returned to zero after each and the sword recovered. These additional shots deliberately hold an effect for the viewer. They do not measure frame time. No combat timing, damage, ammunition, noise or story rule was changed by this pass.

### 09f. The carried kit and the keeper's hand

In the [first rear view](review/load0-rear.png) the two sword tips spread to opposite sides, the bow ran up the quiver and a rectangular scrap of linen came through a leg. The [crossed kit](review/lanterns-rear.png) places the sword housings at separate depths with tips about 30 cm apart. [The harness](review/lanterns-rake.png) uses the original bow's geometry with fitted yew, horn, leather, cord, metal fittings and a shoulder tie. [The ribbon](review/lanterns-knot.png) hangs from the existing hip ring on the pelvis. It retains the broken oath and stays with the actor when he lends the bag. The wardrobe keeps its role mapping and identity tags. The two views now own the outfits and the keepsakes.

An early fitting still had 89 triangle intersections between hilt and quiver. Blender 5.2.6 found none in the final 13 separate rigid prop comparisons. These are common spine mounts. The check excludes a sword against its own lining and does not establish clearance against deforming cloth or hands at every instant. See the earlier moving fit in [sprint](review/load3-sprint.png), [aim](review/load3-aim.png) and [heavy recovery](review/load3-heavy.png) as well as the [later motion study](review/motion5-P01.png).

The [keeper's old grasp](review/furrow-greyfen_C01_portrait.png) held the staff against the heel of an open hand. The [new one](review/bandgrey-greyfen_C01_portrait.png) uses the line of the knuckles and the measured leather radius. A 26 mm shift along the grip left space to bend her elbow. In the [close study](review/motion-staff3-C01.png) her four fingertip markers were 28 to 30 mm from the centre, the post-modifier socket remained coincident with the shaft origin, and the tip was within 1 mm of the floor in standing, recovered and care samples. The sampled walking lift was 29 mm. The isolated pose exercises the care script's staff parking and release methods, without advancing a quest. A first diagnostic compared against the input animation after Godot had restored it. The retained study samples the actual skin during skeleton_updated.

Hearthscale's [first setting](review/millpond-burned_farmstead_M13_portrait.png) put an orchard log through the jaw. [Beside the farmhouse](review/sluice-burned_farmstead_M13_portrait.png) the creature now clears the log. The adjusted eyelids, throat, nostrils, lips and nail beds are visible in [neutral light](review/emberhide-M13.png) and [motion](review/motion4-M13.png). Its ecology entry keeps the same identity and behaviour.

### 10a. Paired cameras

The shoulder and conversation or action cameras covered 33 canonical bodies in 66 frames. Twenty-six rows show live residents, wildlife, Kael or story actors. Seven use the real prepared scene placed for the shot, without triggering a gated encounter. The named C01 conversation and Kael's reply share the shoulder composition. Each row records how it was captured.

* [Kael and the care station](review/company-care.png), [village work](review/company-workers.png), [the road and court](review/company-hearing.png)
* [Wychwood](review/company-hunted.png), [great enemies](review/company-giants.png), [above the trees](review/company-beyond.png)
* [Damp banks](review/company-bank.png), [under stone and water](review/company-hidden.png)

These are inspectable game-scale interpretations. Hands and hair still have simplified edges, some faces fall into roof shadow and foreground furniture can mask parts of the body. The source illustrations contain finer wrinkles, strands and fabric detail. Visual acceptance belongs to the player.

### 10b. Approaches and camera sightlines

Looking north from Wychwood, the camera used to turn 42.63 degrees towards a landmark behind Kael when the boom retracted. It is now within 2.76 degrees of the road in that view. The guide eases off as the camera closes in or the landmark moves behind. It yields to manual orbit and combat. Compare the [earlier angle](review/homeward-wychwood_deep_wood_approach.png) and [revised angle](review/cartwright-wychwood_deep_wood_approach.png).

The early wheel tracks read like two bright painted lines against the dirt. Narrow breaks and worn shoulders vary along each stretch. Compare [Deep Wood before](review/homeward-deep_wood_altar.png) and [after](review/cartwright-deep_wood_altar.png), and [Bandit Road before](review/pilgrim-bandit_road_in.png) and [after](review/cartwright-bandit_road_in.png).

At the farm the [fruit in the camera](review/homeward-burned_farmstead_old_mill.png) prompted a new canopy, branches and small round fruit on the original trunks. See the [mill approach](review/seedward-burned_farmstead_old_mill.png). The earlier [seed record](review/cartwright-burned_farmstead_in.png) also occupied the walking line. It [sits beside the work table](review/seedward-burned_farmstead_in.png) with a separate site for the living graft. Both points have support. DEP-S03 keeps its evidence and reward IDs.

### 10c. Completed internal visual review

Open the [local fitting book](compare.html) for the 33 paired body studies, 32 illustrations, moving poses, paired level cameras and 15 earlier and current districts. The original pack has no independent plate for Kael. The book and 33 editable Blender masters stay outside the Web package.

* The [final study index](review/inspection.json) records 20,155 skin samples across the latest 33 motion studies. Earlier totals above refer to the earlier mesh revisions. The 129 prepared entries select these bodies and retain their variants. Individual NPC routine permutations were not all played.
* The Quality tour covered the six regions, community areas, day and dusk or interior lighting. [West](review/country-west.png), [mill and road](review/country-mill.png), [court](review/country-court.png), [east](review/country-east.png). Supervised and restitution arrangements turned the mill shaft with water. The closed arrangement was dry and stopped.
* The 14 primary and two community connections match the baseline. The 32 directional approaches had 1,280 supported probes, no gaps and no high obstructions. Ten capsule sweeps passed, four hit intended walls. The separate visual triangle pass found the orchard record above, four flat effect planes and the edge of Bram's model in the wider strip. The evidence body stays by the road. The final farm strip is clear.
* These are samples with native transformed Web resources, not a continuous playthrough. The tour uses the normal district owner with the packs available before entry and bypasses plot gates. It cannot establish transition latency, campaign completion, FPS, peak memory, mobile behaviour or personal acceptance.
* The whole-project architecture scan went from 955 diagnostics in 346 files on 0da9a58 to 934 in 333. No new file failed and the five previously flagged scripts in this change still above their old numeric limits did not regress. The global check remains red. Thresholds are unchanged.

### 10d. Hands, clothing and the camera

The earlier [Anwen](review/motion-meal1-C01.png) and [Nessa](review/motion-meal1-C11.png) studies showed bread passing through the palm. Grip height now follows the supporting hand, with the other hand reaching for the edge when free. Anwen keeps the staff in her right hand. See the [lift](review/motion-meal-stitch-C01.png), [Nessa's two-hand grip](review/motion-meal4-C11.png) and the [50 sampled hand offsets](review/meal.json) across 13 rigs in two poses. They range from 3.05 mm inside to 2.99 mm outside the approximated surface. These are nearest sampled vertices, not complete finger simulation. Kael's sample exercises the rig only.

The [current wrap](review/stitch-C01.png) has a shaped lining at the sleeves and falls closer to Anwen's spine. The hand UVs, exposed cuffs, shoulder cloth and rear pinning were adjusted after the grip study. See [the staff](review/motion-staff-stitch-C01.png), [interruption and restoration](review/motion-stitch-C01.png) and the [revised Blender study](review/blender-stitch-C01.png). The updated [study results](review/inspection.json) supersede earlier trial meshes without changing the role mapping.

On the [earlier export](review/cold-review.json), a cold native Windows ANGLE review with all 60 packs mounted took 113.8 seconds in the first drawing step and the process was seen at 1,897,971,712 private bytes. This is a serious performance risk. The all-packs setup differs from a fresh Web game. The observations neither measure Web startup nor establish compliance with the reference PC limits. Retain the existing targets. The final native view may reuse compiled graphics programs from this review in an otherwise isolated profile.

The dialogue cut looks for the speaker's eyes and checks the space occupied by a listener's shoulders and stowed equipment. A clear full-distance shot takes priority over a cut shortened by a wall. Camera collision, held compositions and release stay under the existing owner. Compare the older [forge cut](review/portion-smith_pair.png) and [care close-up](review/portion-hand.png) with the [revised pair](review/townkit-smith_pair.png), [Tor](review/townkit-blacksmith.png), [Anwen](review/townkit-word.png) and [her open hand](review/townkit-hand.png).

Kael's case is narrower, with the arrow seats and carrying straps adjusted to match. He retains the full stock, length, draw and both scabbards. The earlier case crossed a cloak fold during a sidestep and the stowed bow reached the right leg in reverse. A further 15 mm of lateral separation and an adjusted carry angle cleared both on the original 26 sampled poses. A second set of 26 and 13 additional village poses were clear too, as were the 13 cross-assembly comparisons. See the [sampled intersections](review/equipment.json), [rear](review/keeperkit-rear.png), [side](review/keeperkit-side.png), [straps](review/keeperkit-rake.png), [drawn bow](review/keeperkit-aim.png) and [care area](review/townkit-keeper.png). The triangle checks exclude the moving arrows, ties and held weapons.

The stowed bow was physically clear of the head but visually crossed Kael's hair and the string approached his eye in the [old reply angle](review/finalcast-greyfen_P01_portrait.png). The [closer reply](review/countershot-greyfen_P01_portrait.png) keeps the face readable with the weapons still present. A small change of angle is tried before a wide orbit when there is a wall or a listener in the way. The bow can still project behind the head. The three human level-camera pages above now include the revised carrying kit and dialogue cuts.

### 10e. Release artifact review

[Release record](review/release.json) for **web-stream-50d55ce3c169** assembled from source `50d55ce3c1699ea54d12e460b0610701426df335`. The package commit adds the exact Web output, its two project manifests and this offline record. Git delivery and personal acceptance are separate.

| Bytes counted with the release manifest | Previous | Candidate |
|---|---:|---:|
| Whole Web directory | 178,138,757 (169.886 MiB) | 188,375,254 (179.649 MiB) |
| Potato or Balanced opening | 59,266,966 (56.521 MiB) | 56,888,726 (54.253 MiB) |
| Quality opening | 62,037,093 (59.163 MiB) | 59,658,853 (56.895 MiB) |

There are 368,426 bytes of room under 180 MiB. The initial figures include the release manifest and the unique files required for a new game. They exclude later background streaming. At a sustained 20 Mbps the ideal transfer floors are 22.76 and 23.86 seconds for the bytes alone. No measured download or loading time is implied.

The total change is +9.762 MiB. The opening PCK changed by -4.025 MiB, all actor packs together by +6.498 MiB, deferred joinery and masonry by +4.991 MiB and novel packs by +1.703 MiB. The release record breaks down the remaining files. The package sizes do not describe process memory.

* Manifest SHA-256 `6c55a89407b4f23de0b5403d3af108b3b4565d752725522c01d78ce23a7507c3`.
* The 72 Web files include 60 game packs. The decoded export compiled 866 game scripts. The resource comparison retained all 5,407 logical entries and accounted for 192 additions. It checked 202 fitted inputs and their pack owners. Repacked resources were compared using the decompressed native payload where necessary.
* Both opening pack sets and the later content were loaded separately for dependency checks. The camera review then used the complete decoded packs in Godot 4.6.3 Compatibility, with no studio resource overlay. The output includes [the approach](review/released-arrival.png), [bridge](review/released-bridge.png), [Anwen](review/released-word.png) and [interior](review/released-room.png). The isolated Windows review retained the earlier graphics driver shader cache. No player profile or prior save was used.
* The final isolated viewer logged 30.88 seconds for first draw and 61.20 seconds to menu readiness. A single private-memory sample was 1,619,419,136 bytes. These observations materially exceed the reference budgets in this native setup. The two times overlap. The sample is not a peak, and comparing it to the cold observation in 10d does not establish a speedup.
* The original rollback source is recorded above. Its previous Web release was `web-stream-9045a6c5fcbf`. The package preserves the engine, story and background delivery model. Gameplay, iPhone, sustained performance and final visual acceptance remain open. The inherited architecture findings in 10c remain open as well.
