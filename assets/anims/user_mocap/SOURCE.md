# Owner's mocap packs

Uploaded by the project owner on 2026-12-19/20. The owner states these packs are free for
everyone to use (publicly free to download); no licence file is required (DECISIONS.md change
log, 2026-12-20).

| Folder | Pack | Rig | Used |
|---|---|---|---|
| `martial_arts/` | MARTIAL-ARTS-MOCAP: GetUp_WipeBloodfromMouth, BattleTaunts_WithSword (+ face take, skipped), MartialArtsKata, Samurai_DrawSword, thaichitake-12 | Mixamo / Rokoko | every take + segments in the `mocap` library |
| `weapons/` | 11 Xsens weapon takes (bow, grenade throws, knife stabs, gun loading, taunt) | Xsens MVN | every take in the `mocap` library |
| `eric_jacobus/` | MotionLibrary_EricJacobus: 12 Xsens takes (teaching gestures, cross-stage talk, finger wave, rifle walk/run/sprint, sword-carry run-to-sprint, run-jump over an obstacle) | Xsens MVN | every take; Run and Sprint loops cut from these |
| `magic/` | Rokoko Wingardium Leviosa Magic Mocap Pack, Mixamo versions (8 takes) | Mixamo | step 2e |
| `superhero/` | Superhero pack, Mixamo versions (9 takes) | Mixamo | step 2e |

Built by `tools/anim/build_mocap_anims.gd` (retargeted onto the mannequin by `tools/anim/retarget.gd`).
