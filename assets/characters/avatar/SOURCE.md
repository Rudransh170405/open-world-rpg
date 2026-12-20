# Avatar (player body)

- **What:** the owner's own character, a realistic 1.91 m man (73-bone Mixamo skeleton, bone names without a prefix), with 117 Mixamo animations made for it (69 loose files + the 48-clip "Sword and Shield Pack").
- **Licence:** the owner's statement: these assets are free for use for all. No licence file is needed.
- **Raw files:** kept in the owner's Google Drive folder `1r2U3zH4Pvfkp-Okh8CchdOtVa_LGEN8m` (1.4 GB, not in the repo). The repo holds `avatar.fbx` once, plus the built animation library `actors/character/anims/avatar_anims.res`, made by `tools/anim/build_avatar_anims.gd` from a local download of that folder.
- **Import fix:** the corneas imported as opaque white and hid the eyes; `cornea.tres` (clear and glossy) replaces them through the import settings.
- **Note:** the file named "Running.fbx" holds a dive roll and get-up, not a run. The Run loop is built from "sword and shield run".
