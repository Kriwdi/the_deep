#!/usr/bin/env python3
"""Download the CC0 assets the game uses from Poly Haven (polyhaven.com).

All Poly Haven assets are CC0 (public domain). The script writes the files to
assets/ph/ and records every asset with its authors in
assets/ph/CREDITS.json; docs/ASSET_LICENSES.md summarises it.

Usage: python3 tools/fetch_assets.py [--sizes]  (--sizes only prints sizes)
"""
import json
import os
import sys
import urllib.request

API = "https://api.polyhaven.com"
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ph")

# Surface textures (1k): diffuse, OpenGL normal map, AO/rough/metal packed.
TEXTURES = [
    "coast_sand_01",      # sea floor sand
    "coral_gravel",       # coarse sand / rubble patches
    "rock_face_03",       # canyon walls
    "mossy_rock",         # overgrown rock in the shallows
    "rusty_metal_02",     # wreck metal, rusty props
    "wood_floor_deck",    # boat deck
    "metal_plate",        # station walls and floor
    "painted_metal_shutter",  # boat hull and cabin
    "concrete_wall_008",  # station structure
    "denim_fabric",       # weave detail on the dive suits
    "hessian_230",        # the loot bag's sacking
    "rusty_painted_metal",  # flaking paint on wreck hulls and containers
    "rough_wood",         # old mine timbers
    # Per-world terrain sets (Zone.terrain_material(world)).
    "snow_03",            # frozen trench floor (frost grit)
    "marble_cliff_05",    # frozen trench walls (grey-blue, cracked)
    "dark_rock_02",       # basalt: ember rift, caldera, abyss walls
    "terrain_red_01",     # caldera scree
    "brown_mud_03",       # lake of the dead floor
    "lichen_rock",        # lake and lantern garden walls
    "moon_dusted_02",     # lantern garden dust, volcanic ash in the rift
    "shell_floor_01",     # kelp forest shell grit
    "aerial_rocks_02",    # kelp forest walls (mossy boulders)
    "sandstone_cracks",   # drowned temple floor
    "aerial_grass_rock",  # dry grass and rock on the land above the sea
    "seaworn_sandstone_brick",  # the lost city's walls and buildings
    "large_sandstone_blocks",   # the lost city's plazas and steps
    # Interiors: the Dive Station lobby and the safe rooms.
    "white_planks_clean",   # lounge floor, wainscot
    "painted_plaster_wall", # lobby walls
    "anti_skid_tiles",      # safe room deck
    # The land above the sea up close, and worn gear.
    "dry_ground_rocks",     # dry ground with grass between stones (shore, close up)
    "coast_sand_rocks_02",  # stony beach along the waterline
    "rock_boulder_dry",     # sun-dried cliff rock above the sea
    # v0.35: suits, the station and the safe rooms.
    "scuba_suede",          # neoprene-like suit fabric
    "blue_metal_plate",     # painted steel panels, lockers, cabinets
    "herringbone_parquet",  # the lobby lounge floor
    "interior_tiles",       # the lobby hall floor
]

# Models (glTF, 1k textures).
MODELS = [
    "rock_moss_set_01", "rock_moss_set_02", "boulder_01", 
    "namaqualand_boulder_02", "stone_01",
    "rock_07", "dutch_ship_large_01", "treasure_chest", "wooden_crate_01",
    "Barrel_01", "barrel_03", "lambis_shell", "ocean_buoy", "lifebuoy",
    "medical_box", "cannon_01", "old_military_crate", "caged_hanging_light",
    "steel_frame_shelves_01", "metal_tool_chest", "portable_generator",
    "vintage_radio_transceiver", "small_lpg_tank", "signal_flashlight",
    "modular_industrial_pipes_01",
    # Above the sea: shore cliffs, scrub and trees on the headlands.
    "namaqualand_cliff_01", "namaqualand_boulder_04", "quiver_tree_02",
    "shrub_02", "fern_02", "wild_rooibos_bush",
    "dead_tree_trunk_02",
    # Interiors: furniture, plants, lights and clutter.
    "Sofa_01", "ArmChair_01", "CoffeeTable_01", "potted_plant_04",
    "calathea_orbifolia_01", "bronze_whale_statue", "life_jacket",
    "mounted_fluorescent_lights", "metal_office_desk",
    "korean_fire_extinguisher_01", "painted_wooden_bench", "WoodenTable_01",
    "WetFloorSign_01", "rubber_duck_toy", "Television_01",
    # The start: channel markers bobbing at the surface.
    "lateral_sea_marker",
]

# Leaf cards that need their Alpha map merged in (see add_alpha).
FOLIAGE = {"shrub_02", "fern_02", "wild_rooibos_bush", "calathea_orbifolia_01"}

HDRIS = ["kloofendal_48d_partly_cloudy_puresky"]


HEADERS = {"User-Agent": "deep-asset-fetcher/1.0"}


def get_json(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS), timeout=60) as r:
        return json.load(r)


def fetch(url, dest):
    if os.path.exists(dest) and os.path.getsize(dest) > 0:
        return 0
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    with urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS), timeout=120) as r, open(dest + ".part", "wb") as f:
        f.write(r.read())
    os.replace(dest + ".part", dest)
    return os.path.getsize(dest)


def add_alpha(name, alpha_url):
    """Foliage scans keep their leaf cut-outs in a separate Alpha map that
    the glTF pack leaves out: merge it into an RGBA PNG and point the glTF
    at that, so the leaves are cut out instead of drawn as black cards."""
    from PIL import Image  # pip install pillow
    base = os.path.join(ROOT, "models", name)
    alpha = os.path.join(base, "textures", f"{name}_alpha_1k.jpg")
    fetch(alpha_url, alpha)
    diff = os.path.join(base, "textures", f"{name}_diff_1k.jpg")
    png = os.path.join(base, "textures", f"{name}_diff_1k.png")
    if not os.path.exists(png) and os.path.exists(diff):
        rgb = Image.open(diff).convert("RGB")
        a = Image.open(alpha).convert("L").resize(rgb.size)
        rgb.putalpha(a)
        rgb.save(png)
    if os.path.exists(diff):
        os.remove(diff)
    gltf = os.path.join(base, f"{name}.gltf")
    with open(gltf) as f:
        doc = json.load(f)
    for img in doc.get("images", []):
        if img.get("uri", "").endswith(f"{name}_diff_1k.jpg"):
            img["uri"] = img["uri"][:-4] + ".png"
    with open(gltf, "w") as f:
        json.dump(doc, f)
    os.remove(alpha)


def main():
    sizes_only = "--sizes" in sys.argv
    credits = {}
    total = 0
    for kind, names in (("texture", TEXTURES), ("model", MODELS), ("hdri", HDRIS)):
        for name in names:
            info = get_json(f"{API}/info/{name}")
            files = get_json(f"{API}/files/{name}")
            jobs = []
            if kind == "texture":
                for key in ("Diffuse", "nor_gl", "arm"):
                    f = files[key]["1k"]["jpg"]
                    jobs.append((f["url"], os.path.join(ROOT, "textures", name, f"{name}_{key.lower()}.jpg"), f["size"]))
            elif kind == "model":
                g = files["gltf"]["1k"]["gltf"]
                base = os.path.join(ROOT, "models", name)
                jobs.append((g["url"], os.path.join(base, f"{name}.gltf"), g["size"]))
                for rel, f in g["include"].items():
                    jobs.append((f["url"], os.path.join(base, rel), f["size"]))
            else:
                f = files["hdri"]["2k"]["hdr"]
                jobs.append((f["url"], os.path.join(ROOT, "hdri", f"{name}.hdr"), f["size"]))
            size = sum(j[2] for j in jobs)
            total += size
            print(f"{kind:8} {name:32} {size / 1e6:6.1f} MB  polys={info.get('polycount', '-')}")
            credits[name] = {"type": kind, "name": info.get("name", name),
                             "authors": sorted(info.get("authors", {}).keys()),
                             "license": "CC0 1.0", "source": f"https://polyhaven.com/a/{name}"}
            if not sizes_only:
                for url, dest, _ in jobs:
                    fetch(url, dest)
                if kind == "model" and name in FOLIAGE and "Alpha" in files:
                    add_alpha(name, files["Alpha"]["1k"]["jpg"]["url"])
    print(f"total {total / 1e6:.1f} MB")
    if not sizes_only:
        with open(os.path.join(ROOT, "CREDITS.json"), "w") as f:
            json.dump(credits, f, indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
