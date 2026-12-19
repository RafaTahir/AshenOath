"""Partition existing compiled actors without changing their bytes or catalog IDs.

Called only by the pack layout compiler. The catalog supplies transitive resource
closure; the authored destination declaration supplies potential actor presence.
"""

import fnmatch
import json
import re


ACTOR_TEXTURE_DIRECTORIES = (
    "assets_external/design_pack_v1/humans/textures/",
    "assets_external/design_pack_v1/creatures/textures/",
)
ACTOR_IMAGE_DIRECTORIES = tuple(path.removesuffix("textures/") for path in ACTOR_TEXTURE_DIRECTORIES)
TEXTURE_SUFFIXES = {".png", ".jpg", ".jpeg", ".webp"}


def retired_actor_textures(project, resources, selections):
    """Retire stale selectors, preserving compiled, declared and direct users.

    Actor atlases belong to the current dependency ledger. Earlier exports left
    old exact selectors behind when an actor switched to a new atlas. Keep the
    editable files, but stop exporting atlases with no remaining consumer.
    """
    def managed(path):
        return path.removeprefix("res://").startswith(ACTOR_IMAGE_DIRECTORIES)

    candidates = {path for path in selections if managed(path)
                  and any(path.lower().endswith(suffix) for suffix in TEXTURE_SUFFIXES)
                  and not any(c in path for c in "*?[")}
    for directory in ACTOR_IMAGE_DIRECTORIES:
        candidates.update("res://" + path.relative_to(project).as_posix()
                          for path in (project / directory).rglob("*")
                          if path.is_file() and path.suffix.lower() in TEXTURE_SUFFIXES)
    protected = set(resources)
    environment_path = project / "data/environment_material_dependencies.json"
    if environment_path.is_file():
        protected.update(json.loads(environment_path.read_text(encoding="utf-8-sig"))["textures"])
    # Direct runtime loads are outside the compiled actor dependency graph.
    # A directory literal with computed filenames makes the namespace ambiguous;
    # conservatively keep that directory until its users have a resource ledger.
    literal = re.compile(r'''["']([^"'\r\n]+)["']''')
    values = set()
    computed_prefixes = set()
    for script in (project / "scripts").rglob("*.gd"):
        text = script.read_text(encoding="utf-8-sig")
        for match in literal.finditer(text):
            value = match.group(1)
            values.add(value)
            relative = value.removeprefix("res://")
            if not relative.startswith(ACTOR_IMAGE_DIRECTORIES):
                continue
            if not (relative.endswith("/") or "%" in relative or "{" in relative):
                continue
            # Family classification is not a computed filename. Other uses of
            # a directory/template are conservatively treated as live loaders.
            context = text[max(0, match.start() - 40):match.start()]
            if re.search(r"\.(?:begins_with|ends_with|contains|trim_prefix|trim_suffix)\(\s*$", context):
                continue
            computed_prefixes.add(re.split(r"[%{]", relative, maxsplit=1)[0])
    ambiguous = tuple(computed_prefixes)
    for path in candidates:
        relative = path.removeprefix("res://")
        if path in values or relative.rsplit("/", 1)[-1] in values or (ambiguous and relative.startswith(ambiguous)):
            protected.add(path)
    return candidates - protected


def partition_actor_packs(project, config, sections, manifest, catalog, standalone):
    designs = json.loads((project / "data/design_pack_assets.json").read_text(encoding="utf-8-sig"))["assets"]
    requirements = json.loads((project / "data/zone_actor_requirements.json").read_text(encoding="utf-8-sig"))
    sources = {record["path"]: key for key, record in designs.items()}
    resources = {}
    roles = {}
    for actor in catalog.values():
        asset = sources.get(actor["source"])
        if asset is None:
            raise ValueError("Prepared actor has no destination identity: " + actor["source"])
        pack = "actor_" + asset.lower()
        roles[actor["role"]] = pack
        paths = {actor["path"], *actor["resource_dependencies"], *actor["animation_resources"]}
        # One authored fit for every alias, owned by the canonical body pack.
        fitting = "assets/grounded/" + asset.lower() + "_torso.res"
        if (project / fitting).is_file():
            paths.add("res://" + fitting)
        if actor["source"].removeprefix("res://") not in standalone:
            paths.add(actor["source"])
        for path in paths:
            resources.setdefault(path, set()).add(pack)
    runtime = json.loads((project / "runtime_asset_manifest.json").read_text(encoding="utf-8-sig"))
    for record in runtime["roles"].values():
        asset = record.get("design_id")
        if asset not in designs:
            continue
        for resource in record.get("runtime_files", []):
            path = resource["path"]
            if path.removeprefix("res://") not in standalone:
                resources.setdefault(path, set()).add("actor_" + asset.lower())
    # The knight equips the scythe and its sword-free body after its actor pack mounts.
    for name in ("grave_tithe_scythe.scn", "gravebound_reaped_armour.res",
                 "len_empty_watch_plate.res", "len_unfinished_profile.scn", "len_arriving_at_the_grave.scn"):
        resources.setdefault("res://assets/characters/" + name, set()).add("actor_m04")
    resources.setdefault("res://assets/characters/roadbound_retainer.res", set()).add("actor_m04")
    resources.setdefault("res://assets/characters/roadbound_blade_point.res", set()).add("actor_m04")
    resources.setdefault("res://assets/characters/halvern_unhelmed/halverns_face_and_coat.res", set()).add("actor_m04")
    resources.setdefault("res://assets/characters/halvern_unhelmed/halverns_eyelids.res", set()).add("actor_m04")
    resources.setdefault("res://assets/characters/halvern_unhelmed/dented_sallet.res", set()).add("actor_m04")
    resources.setdefault("res://assets/characters/rootbound_cart_iron.res", set()).add("actor_m06")
    resources.setdefault("res://assets/characters/rootbound_shoulder_axle.res", set()).add("actor_m06")
    resources.setdefault("res://assets/characters/ashwing_membranes.res", set()).add("actor_m07")
    resources.setdefault("res://assets/characters/white_hart_rain.res", set()).add("actor_m08")
    resources.setdefault("res://assets/characters/wychwood_hunters/m02_healed_shin.res", set()).add("actor_m02")
    resources.setdefault("res://assets/characters/wychwood_hunters/m02_closed_eye.res", set()).add("actor_m02")
    resources.setdefault("res://assets/characters/wychwood_hunters/m02_interrupted_step.res", set()).add("actor_m02")
    resources.setdefault("res://assets/characters/silt_maw/sluice_sortings.scn", set()).add("actor_m09")
    resources.setdefault("res://assets/characters/millback_wheel_wear.res", set()).add("actor_m10")
    resources.setdefault("res://assets/characters/cairn_mother_travelling_foot.res", set()).add("actor_m17")
    resources.setdefault("res://assets/characters/shroud_swimmer_fin_folds.res", set()).add("actor_m18")
    resources.setdefault("res://assets/characters/wychwood_hunters/roadside_crow.scn", set()).add("actor_m20")
    for piece in ("wychwood_brute_root_body", "wychwood_brute_root_grip", "wychwood_broken_shaft", "wychwood_brute_oathfire_grain"):
        resources.setdefault("res://assets/characters/" + piece + ".res", set()).add("actor_m20")
    resources.setdefault("res://assets/characters/glassmoth_wing_windows.res", set()).add("actor_m11")
    resources.setdefault("res://assets/characters/glassmoth_thoracic_ruff.res", set()).add("actor_m11")
    resources.setdefault("res://assets/characters/gallows_weaver/old_frame_and_root.res", set()).add("actor_m14")
    resources.setdefault("res://assets/characters/reed_choir_shoulder_chaff.res", set()).add("actor_m15")
    # The companion and enemy share a pack, while only the companion binds this material.
    resources.setdefault("res://assets/companions/bracken_warmstone_scales.res", set()).add("actor_m13")
    resources.setdefault("res://assets/companions/bracken_jaw_hollow.res", set()).add("actor_m13")
    resources.setdefault("res://assets/companions/brackens_travel_crust.res", set()).add("actor_m13")
    resources.setdefault("res://assets/companions/bracken_parcel_blink.res", set()).add("actor_m13")
    resources.setdefault("res://assets/companions/brackens_sleeping_lids.res", set()).add("actor_m13")
    resources.setdefault("res://assets/companions/brackens_resting_flanks.res", set()).add("actor_m13")
    resources.setdefault("res://assets/companions/brackens_scenting_nostrils.res", set()).add("actor_m13")
    resources.setdefault("res://assets/companions/brackens_spring_plates.res", set()).add("actor_m13")
    resources.setdefault("res://assets/companions/brackens_trail_turn.res", set()).add("actor_m13")
    resources.setdefault("res://assets/characters/kael_road_scabbards.res", set()).add("actor_p01")
    resources.setdefault("res://assets/characters/kaels_bow_and_baldric.res", set()).add("actor_p01")
    resources.setdefault("res://assets/characters/kaels_road_sheath.res", set()).add("actor_p01")
    resources.setdefault("res://assets/characters/kael_field_quiver.res", set()).add("actor_p01")
    resources.setdefault("res://assets/characters/kaels_road_fletching.res", set()).add("actor_p01")
    resources.setdefault("res://assets/characters/kael_hunter_hair.res", set()).add("actor_p01")
    resources.setdefault("res://assets/characters/kaels_wychwood_sweat.res", set()).add("actor_p01")
    resources.setdefault("res://assets/characters/kael_travel_cloak.res", set()).add("actor_p01")
    resources.setdefault("res://assets/characters/kael_mira_dressing.res", set()).add("actor_p01")
    resources.setdefault("res://assets/characters/kaels_bakery_boot.res", set()).add("actor_p01")
    resources.setdefault("res://assets/characters/kaels_damp_road_boots.res", set()).add("actor_p01")
    resources.setdefault("res://assets/characters/kael_eastern_crossing_wrist.res", set()).add("actor_p01")
    for path in ("kael_travel_pack.res", "kael_travel_pack_ground.res"):
        resources.setdefault("res://assets/characters/" + path, set()).add("actor_p01")
    for name in ("kael_hand_exam_body.res", "kael_uncovered_right_hand.res", "kael_oath_scars.res",
                 "kael_oath_heat_mark.res", "kael_right_glove.res"):
        resources.setdefault("res://assets/characters/" + name, set()).add("actor_p01")
    resources.setdefault("res://assets/characters/rook_boot_polish.tres", set()).add("actor_c02")
    # These garments are fitted to their named actors after the prepared body loads.
    for owner, path in (
        ("actor_p01", "res://assets_external/characters_prepared/opening/kael_hunter_cuff.res"),
        ("actor_c01", "res://assets_external/characters_prepared/opening/anwen_shawl_mend.res"),
        ("actor_c01", "res://assets_external/characters_prepared/opening/anwen_keeper_groom.res"),
        ("actor_c01", "res://assets_external/characters_prepared/opening/anwen_working_hands.res"),
        ("actor_c01", "res://assets/characters/anwens_freight_bill.res"),
        ("actor_c02", "res://assets/characters/rook_cart_coat.res"),
        ("actor_c02", "res://assets/narrative_props/greyfen/orens_bearded_mare.webp"),
        ("actor_c02", "res://assets/characters/rook_boot_repairs.res"),
        ("actor_c02", "res://assets/characters/rook_travel_curls.res"),
        ("actor_c02", "res://assets/characters/rook_bakehouse_flour.res"),
        ("actor_c03", "res://assets/characters/mira_stillroom_apron.res"),
        ("actor_c03", "res://assets/characters/mira_work_braid.res"),
        ("actor_c03", "res://assets/characters/mira_pot_mark.res"),
        ("actor_c03", "res://assets/characters/mira_collar_flour.res"),
        ("actor_c04", "res://assets_external/characters_prepared/opening/tor_forge_apron.res"),
        ("actor_c04", "res://assets/characters/tor_silver_beard.res"),
        ("actor_c04", "res://assets/characters/tors_healed_cheek.res"),
        ("actor_c04", "res://assets/characters/tor_binding_wire.res"),
        ("actor_c04", "res://assets/characters/tor_forge_hair.res"),
        ("actor_c04", "res://assets/characters/tors_wedge_bag.res"),
        ("actor_c05", "res://assets_external/characters_prepared/opening/elna_linen_band.res"),
        ("actor_c05", "res://assets/characters/elna_worked_hands.res"),
        ("actor_c05", "res://assets/characters/elna_elbow_patch.res"),
        ("actor_c05", "res://assets/characters/elna_dress_pockets.res"),
        ("actor_c05", "res://assets/characters/elna_iron_grey_coil.res"),
        ("actor_c06", "res://assets/characters/lantern_ferrymans_beard.res"),
        ("actor_c06", "res://assets/characters/toma_field_complexion.res"),
        ("actor_c06", "res://assets/characters/toma_pells_knit_cap.res"),
        ("actor_c06", "res://assets/characters/toma_field_forelock.res"),
        ("actor_c06", "res://assets/characters/tomas_field_trousers.res"),
        ("actor_c07", "res://assets_external/characters_prepared/characters/senn_cut_oath_ribbon.res"),
        ("actor_c07", "res://assets/characters/senn_healed_little_finger.scn"),
        ("actor_c07", "res://assets/characters/senn_account_hand.res"),
        ("actor_c07", "res://assets/characters/senn_tower_eyes.res"),
        ("actor_c07", "res://assets/characters/senn_shaving_nick.res"),
        ("actor_c07", "res://assets/characters/senn_mail_under_coat.res"),
        ("actor_m01", "res://assets/characters/wychwood_hunters/m01_forearm_nap.res"),
        ("actor_m01", "res://assets/characters/wychwood_hunters/m01_wrist_iron.res"),
        ("actor_m01", "res://assets/characters/wychwood_hunters/m01_extra_knuckles.res"),
        ("actor_m01", "res://assets/characters/wychwood_hunters/m01_ditch_stones.res"),
        ("actor_m01", "res://assets/characters/wychwood_hunters/m01_ditch_bone.res"),
        ("actor_m01", "res://assets/characters/wychwood_hunters/m01_split_ring_nail.res"),
        ("actor_m19", "res://assets/characters/wychwood_raider_freight_boards.res"),
        ("actor_m19", "res://assets/characters/wychwood_raider_bound_foot.res"),
        ("actor_m19", "res://assets/characters/wychwood_raider_shadowed_cheek.res"),
        ("actor_m19", "res://assets/characters/wychwood_raider_road_answer.res"),
        ("actor_m03", "res://assets/characters/bog_wretch/bog_wretch_marsh_arm.res"),
        ("actor_m05", "res://assets/characters/bell_eaters_swinging_clapper.res"),
        ("actor_m07", "res://assets/characters/ashwings_breath_pouch.res"),
        ("actor_m07", "res://assets/characters/ashwings_ash_rimmed_nares.res"),
        ("actor_c08", "res://assets/characters/edric_court_coat.res"),
        ("actor_c08", "res://assets/characters/edric/edrics_drinking_cup.res"),
        ("actor_c09", "res://assets/characters/vales_reading_brow.res"),
        ("actor_c09", "res://assets/characters/vale_silver_coils.res"),
        ("actor_c09", "res://assets/characters/vale_archive_ink.res"),
        ("actor_c09", "res://assets/characters/vale_torn_cuff.res"),
        ("actor_c09", "res://assets/characters/vales_three_pens.res"),
        ("actor_c09", "res://assets/characters/vale_waits_to_write.res"),
        ("actor_c10", "res://assets/characters/merrow_counting_cuffs.res"),
        ("actor_c10", "res://assets/characters/merrows_office_coat.res"),
        ("actor_c10", "res://assets/characters/merrow_flour_boots.res"),
        ("actor_c10", "res://assets/characters/merrows_worn_key.res"),
        ("actor_c11", "res://assets/characters/nessa_flour_canvas.res"),
        ("actor_c11", "res://assets/characters/nessa_oven_cuffs.res"),
        ("actor_c11", "res://assets/characters/nessas_baking_kerchief.res"),
        ("actor_c11", "res://assets/characters/nessas_bakery_complexion.res"),
        ("actor_c11", "res://assets/characters/nessas_cold_cup.res"),
        ("actor_c12", "res://assets/characters/nera_crossing_scarf.res"),
        ("actor_c12", "res://assets/characters/nera_blue_belt_strip.res"),
        ("actor_c12", "res://assets/characters/neras_spare_line.res"),
        ("actor_c12", "res://assets/characters/neras_mended_coat.res"),
        ("actor_c12", "res://assets/characters/nera_drawn_back_hair.res"),
        ("actor_c12", "res://assets/characters/nera_lower_lip_scar.res"),
    ):
        resources.setdefault(path, set()).add(owner)
    for owner, wardrobe, motion in (
        ("actor_m01", "wychwood_hunters/m01_shroud", "wychwood_hunters/m01_motion"),
        ("actor_m02", "wychwood_hunters/m02_vanes", "wychwood_hunters/m02_motion"),
        ("actor_m19", "wychwood_raider_regalia", "wychwood_raider_motion"),
        ("actor_m20", "wychwood_brute_regalia", "wychwood_brute_motion"),
    ):
        for asset in (wardrobe, motion):
            resources.setdefault("res://assets/characters/" + asset + ".res", set()).add(owner)
    # Pigment atlases are loaded after their actor mounts, so they do not
    # appear among the prepared scene's native PBR dependencies.
    pigments = json.loads((project / "data/monster_material_profiles.json").read_text(encoding="utf-8-sig"))
    for asset, profile in pigments["assets"].items():
        for recipe in profile["materials"].values():
            if "authored_albedo" not in recipe:
                continue
            path = recipe["authored_albedo"]
            prefix = "res://assets_external/design_pack_v1/creatures/textures/"
            if (asset not in designs or not isinstance(path, str) or not path.startswith(prefix)
                    or "/" in path[len(prefix):] or not path.endswith(".png")
                    or not (project / path.removeprefix("res://")).is_file()):
                raise ValueError(f"Invalid authored albedo for {asset}: {path!r}")
            resources.setdefault(path, set()).add("actor_" + asset.lower())
    owners = {path: next(iter(users)) if len(users) == 1 else "actor_shared"
              for path, users in resources.items()}
    pack_ids = sorted(set(owners.values()))
    template = dict(config[sections["Runtime Pack Monsters"]])
    for pack_id in pack_ids:
        name = "Runtime Pack " + pack_id
        if name not in sections:
            index = max(int(s.split(".")[1]) for s in config.sections() if "." in s) + 1
            section = "preset." + str(index)
            sections[name] = section
            config[section] = dict(template)
            config[section]["name"] = json.dumps(name)
            config[section + ".options"] = {"variant/extensions_support": "false"}
        dependencies = ["base"]
        if pack_id != "actor_shared" and any(pack_id in users and owners[path] == "actor_shared" for path, users in resources.items()):
            dependencies.append("actor_shared")
        record = manifest["packs"].setdefault(pack_id, {
            "version": "pending-build", "url": "", "bytes": 0, "sha256": "",
            "entry_scene": "", "status": "awaiting_source_aligned_build", "preload_priority": 20,
        })
        record["dependencies"] = dependencies
        record["contents"] = sorted(p for p, owner in owners.items() if owner == pack_id)
        manifest["pack_presets"][pack_id] = name

    excluded_sources = {"res://" + path for path in standalone}
    actor_paths = set(resources) | excluded_sources
    prior_selections = set()
    for section in sections.values():
        encoded = config[section].get("export_files", "PackedStringArray()")
        prior_selections.update(json.loads("[" + encoded.removeprefix("PackedStringArray(").removesuffix(")") + "]"))
        prior_selections.update("res://" + path.removeprefix("res://")
                                for path in json.loads(config[section].get("include_filter", '""')).split(",") if path)
    retired_textures = retired_actor_textures(project, resources, prior_selections)
    for name, section in sections.items():
        encoded = config[section].get("export_files", "PackedStringArray()")
        selected = set(json.loads("[" + encoded.removeprefix("PackedStringArray(").removesuffix(")") + "]"))
        included = set(json.loads(config[section].get("include_filter", '""')).split(",")) - {""}
        excluded = set(json.loads(config[section].get("exclude_filter", '""')).split(",")) - {""}
        pack_id = name.removeprefix("Runtime Pack ")
        selected.difference_update(actor_paths)
        selected.difference_update(retired_textures)
        for path in retired_textures:
            relative = path.removeprefix("res://")
            included.discard(relative)
            excluded.add(relative)
        # Broad compiled-actor selectors would resurrect already partitioned
        # scenes; selecting each catalog path also omits stale compiler outputs.
        included = {p for p in included if not p.startswith("assets_external/characters_prepared/")}
        if pack_id in pack_ids:
            selected = {p for p, owner in owners.items() if owner == pack_id}
            included.clear()
            excluded = {"art_review/*", "art_review/**/*", "scripts/*", "data/*"}
            excluded.update(path.removeprefix("res://") for path in retired_textures)
        for path in actor_paths:
            relative = path.removeprefix("res://")
            included.discard(relative)
            if owners.get(path) == pack_id:
                # Remove inherited blanket filters only for the dedicated pack.
                excluded = {p for p in excluded if not fnmatch.fnmatchcase(relative, p)}
                selected.add(path)
            else:
                excluded.add(relative)
        config[section]["export_files"] = "PackedStringArray(" + ", ".join(json.dumps(p) for p in sorted(selected)) + ")"
        config[section]["include_filter"] = json.dumps(",".join(sorted(included)))
        config[section]["exclude_filter"] = json.dumps(",".join(sorted(excluded)))

    # These were the same character textures now assigned to their actor owner.
    # Retire the empty transport rather than ship a dummy PCK or duplicate pixels.
    old_materials = "Runtime Pack Opening Materials"
    if old_materials in sections:
        section = sections[old_materials]
        if config[section]["export_files"] != "PackedStringArray()" or config[section]["include_filter"] != '""':
            raise ValueError("Opening Materials still has resources; cannot retire its ownership")
        config.remove_section(section)
        config.remove_section(section + ".options")
        sections.pop(old_materials)
        manifest["packs"].pop("opening_materials", None)
        manifest["pack_presets"].pop("opening_materials", None)
        for record in manifest["packs"].values():
            record["dependencies"] = [p for p in record.get("dependencies", []) if p != "opening_materials"]
    manifest["packs"]["opening"]["contents"] = ["greyfen", "shared_opening_scenery", "opening_audio"]

    ecology = json.loads((project / "data/design_pack_ecology.json").read_text(encoding="utf-8-sig"))
    zones = {}
    for zone, actors in requirements["zones"].items():
        actors = set(actors) | set(requirements["shared"])
        actors.update(row["design"] for row in ecology["sightings"] if row["zone"] == zone)
        unknown = actors - set(designs)
        if unknown:
            raise ValueError(f"Unknown actors in {zone}: {sorted(unknown)}")
        environment = ["base", "opening"]
        if zone in {"wychwood", "cemetery", "ruins"}:
            environment.append("adjacent")
        elif zone != "greyfen":
            environment.append("campaign")
        zones[zone] = environment + ["actor_" + asset.lower() for asset in sorted(actors)]
    zones["long_road"] = zones["bandit_road"]
    manifest["zone_dependencies"] = zones
    manifest["actor_packs"] = roles
    manifest["actor_resource_owners"] = owners
    # The covered fresh start is not a saved or returning Greyfen destination.
    # Keep those complete requirements unchanged for the existing travel gate.
    fresh_exclusions = requirements.get("fresh_start_exclusions", {})
    excluded_packs = {"actor_" + asset.lower() for asset in fresh_exclusions}
    if not excluded_packs.issubset(zones["greyfen"]) or any(
        not isinstance(reason, str) or not reason.strip() for reason in fresh_exclusions.values()
    ):
        raise ValueError("Fresh-start actor exclusions must name Greyfen actors and document the later gate")
    manifest["startup_dependencies"] = [pack for pack in zones["greyfen"] if pack not in excluded_packs]

    # Godot stops reading presets at the first missing numeric index.
    # Removing the retired transport must not hide later actor presets.
    presets = [(name, dict(config[section]), dict(config[section + ".options"]))
               for name, section in sorted(sections.items(), key=lambda row: int(row[1].split(".")[1]))]
    for section in list(config.sections()):
        if section.startswith("preset."):
            config.remove_section(section)
    sections.clear()
    for index, (name, settings, options) in enumerate(presets):
        section = "preset." + str(index)
        config[section] = settings
        config[section + ".options"] = options
        sections[name] = section
