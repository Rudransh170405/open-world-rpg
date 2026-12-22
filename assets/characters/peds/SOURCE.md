# City people

- **Source:** Microsoft Rocketbox avatar and animation library, https://github.com/microsoft/Microsoft-Rocketbox
- **Licence:** MIT (`LICENSE.txt`), Copyright (c) Microsoft Corporation
- **Used:** 45 adult avatars (highest-detail meshes) and 94 animation clips.
- **Changed:** posed and re-skinned to our avatar's skeleton, colour textures as 2048 px JPG, normal maps as 1024 px JPG
  (green flipped for Godot), clips retargeted (`actors/npc/ped_anims.res`).
- **Rebuild:** `tools/anim/ped_textures.py`, then `tools/anim/build_peds.gd` (`bodies` and `anims`).
