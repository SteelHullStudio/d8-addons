# d8-custom-models

<!-- links -->
**Page:** [d8-custom-models on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/8-day8-addons) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-addons/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.253 or newer. Install: copy `resources/d8-custom-models` from the download into your server folder, add `ensure d8-custom-models` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-addons/issues).
<!-- links -->

Load `.fbx`, `.glb` and `.obj` 3D models directly from Lua in Day8 without installing Unity or compiling `.unity3d` asset bundles. Attach rigid armor pieces and props to player bones, and adjust scale, color, metallic, smoothness and emission live from Lua.

## Quick Start

1. Export your model from Blender (or any 3D editor) as `.fbx`, `.glb`, or `.obj` (+ `.mtl` / `.png`).
   - Binary FBX (7.1–7.7) and ASCII FBX are supported. Embedded textures in `.fbx` and `.glb` are loaded automatically.
   - Multi-part files can spawn a single named node with `models/armor.fbx?Helmet`.
2. Copy the file into `resources/d8-custom-models/models/`.
3. List the file in `resource.lua` under `files { ... }` so Day8 syncs it to every joining player automatically.
4. Add a preset in `config.lua` or test immediately in-game:
   - `/equipmodel helm`: equips the bundled sample knight helm on the `Head` bone.
   - `/equipmodel knight`: equips the helm and both pauldrons.
   - `/equipmodel clear`: removes all equipped pieces.
   - `/modelcolor head #2a2e38 0.9 0.7`: recolors and adjusts metallic/smoothness live.
   - `/modelscale head 1.1`: scales live (or pass three numbers `sx sy sz`).
   - `/spawnmodel models/knight_helm.fbx 1.0`: spawns a model in front of you (`clear` removes them).
   - `/modelinfo`: prints the model's child node names and material names to the console.

## Notes on Armor and Rigs

- **Rigid armor pieces** (helmets, pauldrons, chestplates, bracers, shields, capes, weapons) work directly out of `.fbx`/`.glb`/`.obj` by attaching each piece to a player bone (`Head`, `Spine2`, `LeftShoulder`, `RightShoulder`, `LeftForeArm`, `RightHand`, etc.) via `AttachObjectToEntity`.
- **Skinned full-body mesh deformation** (one continuous mesh bending across multiple bones with skin weights) is not rebound to the game's skeleton by the direct mesh loader; split rigid armor parts per bone or use a rigged Unity bundle when continuous skin deformation is required.

## Included Sample Assets

`models/knight_helm.fbx`, `models/knight_pauldron.obj` and `models/knight_pauldron.mtl` are original low-poly sample meshes created by Steel Hull Studio under the MIT licence.
