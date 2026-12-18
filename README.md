# MultiFX - 25 effects in one Resolume FFGL plugin

One effect, one **Effect** dropdown, 25 looks:

Depth · Flow Melt · Optical Flow · Displace · Pixel · Edge · Normals · Echo · Quadtree · Modulo · Hatch · Psy · ASCII ·
Glass Map · Color · Sort · Mosh · Dither · Glitch · CA · Trace · Prism · Flux · Flow Grid · Lines

Targets Windows 11 (x64) and macOS (Intel x86_64; the CI build is universal, so Apple Silicon works too).
Plugin ID `MFX1`, FFGL 2.1, one input.

## Controls

The dropdown picks the effect; every other control is shared and changes meaning per effect. All run 0-1.

| Control | |
|---|---|
| **Effect** | which of the 25 looks |
| **Mix** | dry/wet |
| **Amount, Scale, Detail, Angle, Hue, Color** | the effect's main knobs (table below) |
| **Speed** | animation rate (0 = frozen) |
| **Flow Gain** | how strongly detected video motion drives the flow-based effects |
| **Refresh** | button; Mosh uses it as a clean "I-frame". Does nothing elsewhere |

Switching effect clears that effect's feedback, so it always starts clean.

| Effect | Amount | Scale | Detail | Angle | Hue | Color | Other |
|---|---|---|---|---|---|---|---|
| **Depth** | camera travel | pinned height | depth-of-field | orbit phase | fog tint | fog amount | |
| **Flow Melt** ◆ | melt persistence | ripple size | drip off edges | gravity direction | colour drift | | Flow Gain |
| **Optical Flow** ◆ | gain | needle density | picture underneath | | colour rotation | colour vs white | Flow Gain |
| **Displace** | strength | noise size | luma-along-Angle ↔ colour-steered | push direction | noise warp | RGB split | |
| **Pixel** | block size | block aspect | posterize | grid rotation | per-block hue scatter | gaps | Speed: shimmer |
| **Edge** | gain | line width | threshold | picture under lines | edge hue | white ↔ direction colours | |
| **Normals** | bump | light height | normal map ↔ lit | light direction | light tint | specular | Speed: light orbit |
| **Echo** | echo length | zoom (.5 none) | lighten ↔ cross-fade | rotation (.5 none) | hue shift per echo | RGB split | |
| **Quadtree** | sensitivity | outline width | max depth | | outline hue | outline colour | Speed: pulse |
| **Modulo** | colour wrap | tile count | repeat ↔ mirror | tile rotation | colour offset | channel spread | |
| **Hatch** | ink density | line spacing | layers | direction | ink tint | black ↔ picture colour | Speed: wobble |
| **Psy** | warp | warp frequency | rings | kaleidoscope segments | palette phase | recolour | |
| **ASCII** | contrast | character size | picture behind text | scroll | text tint | mono ↔ picture colour | Speed: flicker |
| **Glass Map** | refraction | pattern size | ribs ↔ domed cells | rotation / light | tint | dispersion | Speed: drift |
| **Color** | contrast | gamma | posterize | split-tone hue | hue rotation | saturation | Speed: hue cycle |
| **Sort** | threshold | run length | window width | direction | | dark→light ↔ light→dark | Speed: wobble |
| **Mosh** ◆ | how long old picture hangs on | block size | vector blockiness | | | new-picture leak | Refresh, Flow Gain |
| **Dither** | fewer levels | dot size | Bayer ↔ noise | | duotone hue | per-channel ↔ duotone | Speed: crawl |
| **Glitch** | amount | slice height | shift distance | split direction | colour corruption | RGB split | Speed: rate |
| **CA** | strength | radial ↔ linear | keep centre sharp | direction | spectrum rotation | fringe saturation | Speed: pulse |
| **Trace** | trail length | edge width | edges ↔ motion | trail drift | trail hue | white ↔ rainbow | Speed: colour cycle |
| **Prism** | refraction | clear centre | facets (3-12) | rotation | facet tint | dispersion | Speed: spin |
| **Flux** ◆ | current strength | eddy size | fine eddies | drift | colour drift | refill speed | Flow Gain |
| **Flow Grid** ◆ | spring-back time | grid density | picture in cells | grid rotation | line colour | line thickness | Flow Gain |
| **Lines** | wobble height | line density | even ↔ brightness-thick | direction | line tint | mono ↔ picture colour | Speed: ripple |

◆ = uses optical flow (computed only while one of these is selected).

Notes on how things work:

* **Depth** has no depth sensor to read: brightness is used as the height field. It works best on footage with clear
  light/dark separation.
* **Optical flow** is a Lucas-Kanade solver on luminance at quarter resolution with temporal smoothing. It follows
  motion of up to roughly 14 px/frame (at 720p); faster motion is clamped.
* **Sort** approximates pixel sorting per pixel in a single pass (it finds the run, ranks 16 samples of it, and picks
  the one belonging at this position), so long runs sort in steps rather than perfectly.
* Pixel-size controls scale with the frame height (they are authored for 720p), so a preset looks the same at 1080p or 4K.
* **Heavy ones** on an Intel iGPU Mac: Sort, Quadtree, Depth, Glass Map, Flow Grid. Lower the comp resolution first.

## Build

### Easiest: let GitHub build both

Push this folder to a GitHub repo. The workflow in `.github/workflows/build.yml` builds the Windows DLL and the macOS
bundle and attaches them as downloadable artifacts (Actions tab), and runs the shader test.

### Locally

Needs CMake ≥ 3.15 and git (the FFGL SDK is downloaded automatically, pinned to a commit; or pass `-DFFGL_SDK_DIR=<path to a checkout of resolume/ffgl>`).

```
# Windows (Visual Studio 2019/2022, x64)
cmake -S . -B build -A x64
cmake --build build --config Release          # -> build/out/Release/MultiFX.dll

# macOS (Xcode command line tools)
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build                           # -> build/out/MultiFX.bundle  (x86_64 + arm64)
# Intel only:  add  -DCMAKE_OSX_ARCHITECTURES=x86_64
```

### Install

Copy `MultiFX.dll` / `MultiFX.bundle` into Resolume's **Extra Effects** folder
(`Documents/Resolume Arena/Extra Effects`, or `Resolume Avenue`), then restart Resolume.
macOS may quarantine an unsigned bundle you downloaded: `xattr -dr com.apple.quarantine MultiFX.bundle`.

## Project layout

```
shaders/   every effect is one file, fxNN_name.glsl, defining  vec4 effect(vec2 uv)
           prelude.glsl (shared helpers + uniforms), main.glsl, vertex.glsl, copy/flow/final passes
src/       MultiFX.cpp/.h - the FFGL plugin; shaders are embedded into the binary at build time
cmake/     shader embedding + macOS bundle plist
tools/     shader_test.js - headless WebGL2 harness that compiles and renders all 25 effects
docs/      contact sheet of the 25 effects at default settings
```

To add an effect: add `fxNN_name.glsl`, then add its name and file to the two tables at the top of `src/MultiFX.cpp`
and bump `kNumEffects` in `src/MultiFX.h`.

## What was and was not tested

Tested (on Linux, headless): all 25 effect shaders plus the copy / flow / mix passes compile and run, using the same
pass chain as the plugin, over a synthetic moving scene, at 640x360 and 1280x720, with default, extreme (all 0, all 1)
and half-mix settings - no compile errors, no GL errors, no black or NaN output. The embedded shader bytes were
compared against the files. The C++ compiles cleanly (`-Wall -Wextra`) against the FFGL SDK headers.

Not tested: the shader test runs the shaders as GLSL ES 3.00 in WebGL2; the plugin compiles the same source as
`#version 410 core` on a desktop OpenGL driver. The plugin itself has not been linked or run inside Resolume, and the
Windows and macOS binaries have not been built - that is what the CI workflow is for. Expect to do one round of
checking on real hardware (especially Intel Mac graphics drivers, which can be picky about shaders).
