"""Select shared novel files and the field sets requested by their story gates."""

import fnmatch
import json
import re


ACT_DIRECTORY = "data/novel/"
PROP_DIRECTORY = "assets/narrative_props/"
FIELD_DIRECTORY = PROP_DIRECTORY + "field/"
TYPED_FIELD_RUNTIME = "scripts/views/novel/field_performances.gd"
FIELD_RUNTIME_PATHS = {
    "scripts/novel/field_performances.gd",
    TYPED_FIELD_RUNTIME,
}
FIELD_VIEW_DEPENDENCIES = {
    "scripts/views/novel/field_actor_mark.gd",
    "scripts/views/novel/field_stage.gd",
}
WEB_ROOT_PRESETS = {"Web Browser", "Web QA Browser"}
DEPARTURE_RULES = "scripts/core/novel/departure_rules.gd"
COMMUNITY_BOOT_SCRIPT = "scripts/community_campaign.gd"
PROP_CATALOG = PROP_DIRECTORY + "library.json"
ACT_FILES = {f"{ACT_DIRECTORY}act_{act}.json" for act in range(1, 5)}
# Resolved by scene ID after an interaction. Select these dynamic script roots
# alongside the act books so a Continue in any playable sector can run them.
DIRECTION_PROVIDERS = {
    "scripts/views/novel/cinematic_signature_scenes.gd",
    "scripts/views/novel/cinematic_short_scenes.gd",
}
# Exact closures of the five field scenes. Their textures are embedded in these
# resources; the three orchestration scripts under scripts/novel remain in base.
FIELD_PACK_FILES = {
    "novel_field_willow": {
        "willow.tscn", "willow_carry.tscn", "willow_stage.gd",
        "willow_surface.res", "willow_bank.res", "willow_loose.res",
        "willow_rigged.res", "willow_frame.res", "willow_oren.res",
        "willow_rest.res", "willow_porch.res", "willow_graves.res",
        "willow_lift_cloth.res", "willow_hands.tscn",
        "willow_kael_at_the_graves.res", "willow_mira_at_the_graves.res",
    },
    "novel_field_gallery": {"gallery.tscn", "gallery.gd", "gallery_art.scn", "tor_sack_cheek.res"},
    "novel_field_culvert": {
        "culvert.tscn", "culvert_carry.tscn", "culvert_stage.gd",
        "culvert_bank.res", "culvert_cart.res", "culvert_finish.res",
        "culvert_lever.res", "culvert_litter.res", "culvert_ward.res",
        "culvert_wreck.res",
    },
}
FIELD_PACK_PATHS = {pack: {FIELD_DIRECTORY + name for name in names}
                    for pack, names in FIELD_PACK_FILES.items()}
# Presentation ownership. Shared props remain in opening, including the
# shrine still life used in Anwen's Greyfen visit as well as the prologue.
# Unlocks require a journey beyond the starting village. The gate checks
# before Continue and every crossing include these even when returning to
# Greyfen. Keep the small purse coin used at the bakery in opening.
ROAD_PACK = "novel_road_accounts"
ROAD_ACCOUNT_FILES = {
    "assets/characters/ashwing/ash_at_the_bill.png",
    "assets/characters/bell_eater/chest_hollow_study.png",
    "assets/characters/bog_wretch/fallen_fork_study.png",
    "assets/characters/wychwood_hunters/ditch_hand_study.png",
    "assets/characters/wychwood_hunters/raider_bound_foot_study.png",
    "assets/characters/wychwood_hunters/stalker_field_sketch.png",
    "assets/characters/wychwood_hunters/stalker_foreleg_study.png",
    "assets/characters/kael_hand_exam_body.res",
    "assets/characters/kael_oath_heat_mark.res",
    "assets/characters/kael_oath_scars.res",
    "assets/characters/kael_uncovered_right_hand.res",
    "assets/companions/brackens_spring_plates.res",
    PROP_DIRECTORY + "greyfen/carter_at_the_doors.tscn",
    PROP_DIRECTORY + "greyfen/carter_lifts_his_cap.res",
    PROP_DIRECTORY + "deep_wood/fork_load.tscn",
    PROP_DIRECTORY + "deep_wood/kaels_open_travel_pack.res",
    PROP_DIRECTORY + "wychwood/brams_little_purse.res",
    PROP_DIRECTORY + "wychwood/brams_little_purse.tscn",
    PROP_DIRECTORY + "wychwood/brams_little_purse_broad_coin.res",
    PROP_DIRECTORY + "wychwood/brams_little_purse_clipped_coin.res",
    PROP_DIRECTORY + "wychwood/brams_little_purse_horn_button.res",
    PROP_DIRECTORY + "wychwood/kael_checks_bram.res",
    PROP_DIRECTORY + "wychwood/kael_frees_the_cord.res",
    PROP_DIRECTORY + "wychwood/kael_frees_the_cord.tscn",
    PROP_DIRECTORY + "wychwood/sella_with_the_shawl.res",
    PROP_DIRECTORY + "wychwood/sella_with_the_shawl.tscn",
    PROP_DIRECTORY + "wychwood/stone_beside_bram.res",
    PROP_DIRECTORY + "wychwood/stone_beside_bram.tscn",
}

GREYFEN_PRESENTATIONS = {
    "novel_greyfen_square": ("bench_hen_children.", "greyfen_square_hen.", "brams_cart_mare.",
                             "siv_through_the_gate."),
    "novel_greyfen_tor": ("tor_feeds_the_chain.", "tor_lets_go_of_the_chain.", "tor_sets_out_evins_plant.", "tor_at_the_yew.", "tor_after_the_last_stroke.", "tors_repaired_chain.", "evins_dead_plant.", "evins_doorstep.", "yew_chain_gap."),
    "novel_greyfen_bera": ("bera_at_nessas.", "bera_after_supper."),
    "novel_greyfen_pell": ("pell_kitchen_pallet.", "pell_feed_bill.", "pell_fever_pallet.", "pell_keeps_her_drawing.", "pell_under_pillow.", "toma_beside_pell."),
    "novel_greyfen_passenger": ("the_passenger_keeps_his_pot.", "passenger_with_his_pot.", "the_two_chair_bearers.", "passengers_chair_and_pot."),
    "novel_greyfen_elna": ("elna_tends_harls_herbs.", "elna_beside_harls_grave."),
}


# Only these scene-local meshes and textures are exclusively used behind
# the named visit gates. Siv's portraits and the shared shrine still life
# are visible during first control and must remain available there.
VISIT_MESHES = {
    "bera_bread_bundle.res": "novel_greyfen_bera",
    "bera_street_broom.res": "novel_greyfen_bera",
    "nessas_little_roll.res": "novel_greyfen_bera",
    "nessas_roll_grip.res": "novel_greyfen_bera",
    "tors_clean_shirt_sleeves.res": "novel_greyfen_tor",
    "elna_fallen_leaf.res": "novel_greyfen_elna",
    "brams_mare_parted_foreleg.res": "novel_greyfen_square",
}
VISIT_MAPS = {
    "portrait_maps/bera/": "novel_greyfen_bera",
    "portrait_maps/oren/": "novel_prologue",
    "portrait_maps/sella/": "novel_prologue",
    "greyfen/tor_costume/map_": "novel_greyfen_tor",
}


def visit_detail_owner(path):
    if not path.startswith(PROP_DIRECTORY):
        return None
    relative = path[len(PROP_DIRECTORY):]
    if relative.startswith("greyfen/"):
        owner = VISIT_MESHES.get(relative[len("greyfen/"):])
        if owner:
            return owner
    for prefix, owner in VISIT_MAPS.items():
        if relative.startswith(prefix) and re.fullmatch(r"[0-9a-f]{64}\.res", relative[len(prefix):]):
            return owner
    return None


def presentation_owner(path):
    owner = visit_detail_owner(path)
    if owner:
        return owner
    if path.startswith(PROP_DIRECTORY + "prologue/") and not path.endswith("/shrine_still_life.res"):
        return "novel_prologue"
    if path.startswith(PROP_DIRECTORY + "greyfen/"):
        name = path.rsplit("/", 1)[-1]
        for owner, prefixes in GREYFEN_PRESENTATIONS.items():
            if name.startswith(prefixes):
                return owner
    return None


SOURCE_BOOK_FILTERS = {
    f"*AshenOath_The_Road_Between_Crowns.{extension}"
    for extension in ("docx", "epub", "md", "pdf")
}


def _is_novel_path(path):
    return path.removeprefix("res://").casefold().startswith((ACT_DIRECTORY, PROP_DIRECTORY))


def _matches(path, pattern):
    return fnmatch.fnmatchcase(path.casefold(), pattern.removeprefix("res://").casefold())


def _ensure_deferred_presets(config, sections, manifest, deferred):
    campaign = sections["Runtime Pack Campaign"]
    for pack_id in deferred:
        name = "Runtime Pack " + pack_id
        if name not in sections:
            index = max(int(section.split(".")[1]) for section in sections.values()) + 1
            section = "preset." + str(index)
            config[section] = dict(config[campaign])
            config[section]["name"] = json.dumps(name)
            config[section + ".options"] = dict(config[campaign + ".options"])
            sections[name] = section
        manifest["pack_presets"][pack_id] = name
        record = manifest["packs"].setdefault(pack_id, {
            "id": pack_id, "filename": pack_id + ".pck", "url": "packs/" + pack_id + ".pck",
            "version": "pending-build", "sha256": "", "bytes": 0, "entry_scene": "",
            "status": "awaiting_source_aligned_build", "preload_priority": 20,
        })
        record["dependencies"] = ["base"] if pack_id in FIELD_PACK_PATHS else ["base", "opening"]
        if pack_id == "novel_prologue":
            record["preload_priority"] = 1
        record["required_at_startup"] = False
    # The runtime gate evaluates the selected save as well as live progression.
    # Geographic or startup dependencies would bypass that demand-only policy.
    field_ids = deferred.keys()
    for record in manifest["packs"].values():
        if "dependencies" in record:
            record["dependencies"] = [pack for pack in record["dependencies"] if pack not in field_ids]
    if "startup_dependencies" in manifest:
        manifest["startup_dependencies"] = [pack for pack in manifest["startup_dependencies"] if pack not in field_ids]
    for zone, dependencies in manifest.get("zone_dependencies", {}).items():
        manifest["zone_dependencies"][zone] = [pack for pack in dependencies if pack not in field_ids]


def partition_novel_pack(project, config, sections, manifest):
    # A resumed journey can be in any act while standing in Greyfen.
    # Opening is already required there and in every other playable zone.
    opening = manifest["pack_presets"]["opening"]
    if opening not in sections:
        raise ValueError(f"Novel owner export preset is missing: {opening}")
    present_acts = {path for path in ACT_FILES if (project / path).is_file()}
    if present_acts and present_acts != ACT_FILES:
        raise ValueError("Novel acts missing from the project: " + ", ".join(sorted(ACT_FILES - present_acts)))
    field_paths = set().union(*FIELD_PACK_PATHS.values())
    has_field = (
        any((project / path).is_file() for path in FIELD_RUNTIME_PATHS)
        or any((project / path).is_file() for path in field_paths)
        or any(pack in manifest["pack_presets"] for pack in FIELD_PACK_PATHS)
    )
    if has_field:
        missing = sorted(path for path in field_paths if not (project / path).is_file())
        if missing:
            raise ValueError("Novel field resources missing from the project: " + ", ".join(missing))
        if (project / TYPED_FIELD_RUNTIME).is_file():
            missing = sorted(path for path in FIELD_VIEW_DEPENDENCIES if not (project / path).is_file())
            if missing:
                raise ValueError("Novel field view scripts missing from the project: " + ", ".join(missing))

    props = {
        path.relative_to(project).as_posix()
        for path in (project / PROP_DIRECTORY).rglob("*.tscn")
        if path.is_file() and not path.relative_to(project).as_posix().startswith(FIELD_DIRECTORY)
    }
    # The visits load the native pallets and Toma's independently posed figure by path.
    for name in ("pell_kitchen_pallet", "pell_fever_pallet", "toma_beside_pell"):
        pallet = PROP_DIRECTORY + "greyfen/" + name + ".scn"
        if (project / pallet).is_file():
            props.add(pallet)
    # Senn's post, bowl and rod belong to Bandit Road. The area builder and
    # both character performances resolve them after the campaign pack mounts.
    camp_dir = PROP_DIRECTORY + "bandit_road/"
    camp_props = {path.relative_to(project).as_posix() for path in (project / camp_dir).glob("*")
                  if path.is_file() and path.suffix in {".tscn", ".res"}}
    props.difference_update(camp_props)
    presentation = {}
    for path in (project / PROP_DIRECTORY).rglob("*"):
        if not path.is_file() or path.suffix not in {".tscn", ".res", ".scn"}:
            continue
        relative = path.relative_to(project).as_posix()
        owner = presentation_owner(relative)
        if owner:
            presentation.setdefault(owner, set()).add(relative)
    accounts = {path for path in ROAD_ACCOUNT_FILES if (project / path).is_file()}
    if accounts:
        presentation[ROAD_PACK] = accounts
    deferred = {**(FIELD_PACK_PATHS if has_field else {}), **presentation}
    if deferred:
        _ensure_deferred_presets(config, sections, manifest, deferred)
    if accounts:
        for dependencies in manifest.get("zone_dependencies", {}).values():
            dependencies.append(ROAD_PACK)
        owners = manifest.get("actor_resource_owners", {})
        for path in accounts:
            if "res://" + path in owners:
                owners["res://" + path] = ROAD_PACK
    # A restored gate scene may project Siv immediately, before any interaction.
    # Fresh Greyfen uses startup_dependencies and polls for the square after handoff.
    if "novel_greyfen_square" in deferred and "greyfen" in manifest.get("zone_dependencies", {}):
        manifest["zone_dependencies"]["greyfen"].append("novel_greyfen_square")
    if "novel_greyfen_square" in deferred and "novel_prologue" in deferred:
        # The optional Old Stones scene also uses Bram's mare.
        manifest["packs"]["novel_prologue"]["dependencies"].append("novel_greyfen_square")
    presentation_paths = set().union(*presentation.values())
    props.difference_update(presentation_paths)
    catalog = {PROP_CATALOG} if (project / PROP_CATALOG).is_file() else set()
    providers = {path for path in DIRECTION_PROVIDERS if (project / path).is_file()}
    other_novel_files = {
        path.relative_to(project).as_posix()
        for path in (project / ACT_DIRECTORY).rglob("*")
        if path.is_file()
    } - ACT_FILES

    field_presets = {manifest["pack_presets"][pack]: paths
                     for pack, paths in deferred.items()}
    root_scripts = {path for path in FIELD_VIEW_DEPENDENCIES if has_field and (project / path).is_file()}
    # Work controls serve both base stations and the deferred ferry activity.
    root_scripts.update(path for path in (
        "scripts/core/novel/field_contact.gd", "scripts/core/novel/ferry_line.gd",
        "scripts/views/novel/field_work.gd",
        "scripts/views/novel/field_work_controls.gd", "scripts/views/novel/grain_lane_queue.gd",
    ) if (project / path).is_file())
    if (project / DEPARTURE_RULES).is_file():
        if not (project / COMMUNITY_BOOT_SCRIPT).is_file():
            raise ValueError("Web departure rules require " + COMMUNITY_BOOT_SCRIPT)
        # Startup dialogue preloads the ending and campaign rules. The
        # community pack still owns the data those rules read at point of use.
        boot_scripts = [COMMUNITY_BOOT_SCRIPT]
        ending = "scripts/community_ending.gd"
        if (project / ending).is_file():
            boot_scripts.append(ending)
        for path in boot_scripts:
            root_scripts.add(path)
            resource = "res://" + path
            manifest["community_resource_owners"][resource] = "base"
            community = manifest["packs"]["community"]
            community["contents"] = [item for item in community["contents"] if item != resource]
            base = manifest["packs"]["base"]
            if resource not in base["contents"]:
                base["contents"].append(resource)
    root_resources = {"res://" + path for path in root_scripts}
    for name, section in sections.items():
        preset = config[section]
        encoded = preset.get("export_files", "PackedStringArray()")
        files = json.loads("[" + encoded.removeprefix("PackedStringArray(").removesuffix(")") + "]")
        selected = {path for path in files if not _is_novel_path(path)}
        includes = {path for path in json.loads(preset.get("include_filter", '""')).split(",")
                    if path and not _is_novel_path(path)}
        excludes = set(json.loads(preset.get("exclude_filter", '""')).split(",")) - {""}
        if name in field_presets:
            owned = field_presets[name]
            # Dedicated presets have no inherited campaign roots or raw-file
            # filters. Selecting the complete closure also documents ownership.
            preset["export_filter"] = json.dumps("resources")
            selected = {"res://" + path for path in owned}
            includes.clear()
            excludes = {pattern for pattern in excludes
                        if not any(_matches(path, pattern) for path in owned)}
            excludes.update((field_paths | presentation_paths) - owned)
            excludes.update({ACT_DIRECTORY + "*", PROP_CATALOG} | props)
        elif name == opening:
            # JSON is read via FileAccess. Select scenes as resources so Godot
            # discovers their dependencies during export.
            includes.update(ACT_FILES | catalog)
            selected.update("res://" + path for path in props)
            selected.update("res://" + path for path in providers)
            excludes.difference_update(providers)
            excludes = {pattern for pattern in excludes if not (
                _is_novel_path(pattern) and any(
                    _matches(path, pattern)
                    for path in ACT_FILES | catalog | props
                )
            )}
            excludes.update(other_novel_files)
            excludes.add(FIELD_DIRECTORY + "*")
            excludes.update(presentation_paths)
        else:
            excludes.update({ACT_DIRECTORY + "*", PROP_DIRECTORY + "*"})
        if camp_props:
            if name == manifest["pack_presets"]["campaign"]:
                excludes.discard(PROP_DIRECTORY + "*")
                excludes.update(PROP_DIRECTORY + part.name + "/*" for part in (project / PROP_DIRECTORY).iterdir()
                                if part.is_dir() and part.name != "bandit_road")
                excludes.add(PROP_CATALOG)
                excludes.difference_update(camp_props)
                selected.update("res://" + path for path in camp_props)
            else:
                excludes.update(camp_props)
        if name != opening:
            selected.difference_update("res://" + path for path in providers)
            excludes.update(providers)
        if accounts and name != manifest["pack_presets"][ROAD_PACK]:
            selected.difference_update("res://" + path for path in accounts)
            includes.difference_update(accounts)
            excludes.update(accounts)
        # Supplemental packs depend on base for the shared scripts.
        if name in WEB_ROOT_PRESETS:
            selected.update(root_resources)
            excludes.difference_update(root_scripts)
        else:
            selected.difference_update(root_resources)
            includes.difference_update(root_scripts)
            excludes.update(root_scripts)
        excludes.update(SOURCE_BOOK_FILTERS)
        preset["export_files"] = "PackedStringArray(" + ", ".join(map(json.dumps, sorted(selected))) + ")"
        preset["include_filter"] = json.dumps(",".join(sorted(includes)))
        preset["exclude_filter"] = json.dumps(",".join(sorted(excludes)))

    present = {"res://" + path for path in present_acts | catalog | props}
    for pack_id, pack in manifest["packs"].items():
        existing = [path for path in pack.get("contents", []) if path.removeprefix("res://") not in accounts]
        if "contents" in pack:
            pack["contents"] = existing
        if pack_id in deferred:
            pack["contents"] = sorted("res://" + path for path in deferred[pack_id])
        elif any(_is_novel_path(path) for path in existing) or (pack_id == "opening" and present) or (pack_id == "campaign" and camp_props):
            contents = {path for path in existing if not _is_novel_path(path)}
            if pack_id == "opening":
                contents.update(present)
            elif pack_id == "campaign":
                contents.update("res://" + path for path in camp_props)
            pack["contents"] = sorted(contents)
