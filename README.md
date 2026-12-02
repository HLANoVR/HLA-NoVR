# HLA-NoVR
The easiest to use and most flexible NoVR mod for Half-Life: Alyx!

This mod makes the entire game playable, with many VR interactions preserved in some form for a flat screen.

## Installation
[Install the official launcher.](https://github.com/HLANoVR/HLA-NoVR-Launcher#installation-and-usage)

If you use a Steam Deck/Linux, see the [FAQ](https://docs.google.com/document/d/1mlDz24iE1r4Lf16y5N9I37ZIvm4V0ie2Sxg1GBlcs10) for installation instructions.

### Gameplay HUD and weapon hits under Proton

If a NoVR save opens with the weapon selector visible and the lower HUD missing,
use the optional [Proton HUD wrapper](tools/proton-hud.py). It restores health,
resin and the two ammo counts on the verified Windows Alyx client under Proton.
On the supported Windows server build, it also corrects the shot origin for
the pistol and shotgun in NoVR. The restored HUD displays the resin count
after pickup in one place.
It checks the game build and applies the correction in memory during a `-novr`
launch.

Prefix the existing launch command with Python 3, the script and the absolute
path to the Half-Life Alyx installation. The example uses an existing UMU setup.

```sh
python3 tools/proton-hud.py "/path/to/Half-Life Alyx" \
  umu-run "/path/to/Half-Life Alyx/game/bin/win64/hlvr.exe" \
  -novr -vsync +vr_enable_fake_vr 1
```

Keep the runner, environment and game arguments your setup already uses. The
wrapper was tested with UMU-Proton and an existing save on `a2_hideout`.

## Controls
Check the ingame options menu or the [FAQ](https://docs.google.com/document/d/1mlDz24iE1r4Lf16y5N9I37ZIvm4V0ie2Sxg1GBlcs10) for details.

## Official Discord Server for Support
https://discord.gg/AyfBeuZXsR

## Team Members
- Project Management, Steam Deck Version and Motion Controls by Spider-Man

- Former Main Development by GB_2

- Development Support by Esdras Tarsis

- Discord Server Management by Tarek and syph0

- Scripts for Addons by Hypercycle

- Animation Lead, HUD, Development Support and more by withoutaface

- Animation and 3D Modelling by Jake, Demonic, Seal, UnearthlyGoose, MTB and LIL PIF

- Art and Banners by norosetoday and Matteo (previously 50percentJoe)

- Video Editing by beats343

- Launcher Animated Backgrounds by Half-Peeps

## Special Thanks
- JJL772 for making the flashlight and jump scripts: https://github.com/JJL772/half-life-alyx-scripts
- Withoutaface for making the amazing HUD: https://github.com/withoutaface/HLA-NoVR-alyxhl2-ui-weapons
- FrostElex for Storage script from his tools package: https://github.com/FrostSource/hla_extravaganza
