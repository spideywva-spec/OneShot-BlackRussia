# Android to iOS audit

## Preserved repository assets

- The Android implementation remains in place and is not renamed or replaced.
- The original app bundle is preserved at `BlackRussia/BrBase.app`.
- Linux-side metadata inspection confirms bundle ID `com.blackhub.bronline`, version `1.107.0`, build `1163`, minimum iOS `15.0`, and executable `BrBase`.
- `file` identifies `BlackRussia/BrBase.app/BrBase` as a 64-bit Mach-O arm64 executable.
- The packaging script refuses to build an IPA when the original app bundle is absent.

## Android dependencies found

| Area | Android implementation | iOS replacement |
|---|---|---|
| Entry point | JNI exports and class names | Native C export / host app integration |
| Rendering | EGL and `eglSwapBuffers` hook | Metal-compatible host integration and matrix helper |
| Graphics API | OpenGL ES 1/2/3 backend | No OpenGL ES dependency in native component |
| Inline hooks | Dobby, Substrate, And64InlineHook | Not remapped; require BrBase symbols and runtime verification |
| Process memory | `/proc/self/maps`, dlopen/dlsym, fixed offsets | iOS `dyld` image discovery only; game offsets remain unknown |
| Network | Android ARM64 RakNet/RPC offsets | No iOS packets or RPC offsets are assumed |
| Threading | Android pthread + JNI callback thread | Atomic/mutex state and host frame callback model |

## Runtime compatibility

- iOS target architecture: arm64.
- Deployment target: iOS 15.0.
- Bundle ID: `com.blackhub.bronline`.
- Version/build: `1.107.0` / `1163`.
- Android `.so` files are never copied or renamed to `.dylib`.
- The native component is a separate arm64 framework.

## Implemented

- Native C/C++ API with initialization and feature gating.
- Column-major matrix world-to-screen helper.
- iOS main-image discovery through `dyld`.
- Host-independent framework build script.
- Framework and app packaging/verification scripts.
- macOS GitHub Actions build and artifact upload.
- Explicit signed/unsigned packaging states.

## Not implemented or not verified

- The Mach-O executable is preserved, but no iOS disassembly/symbol map from this binary is committed or verified.
- No iOS Black Russia offsets or Mach-O symbols were extracted.
- ESP, skeleton, vehicle, ped, camera, player pools, and world mutations are not claimed working.
- Android Dobby/Substrate/EGL hooks cannot be reused on iOS.
- RakNet send/receive hooks and RPC bodies have no iOS mapping.
- Metal overlay rendering has no verified host frame callback or game-layer integration.
- APP launch loading is packaging-level only until the original executable and host integration are inspected.

## Android feature audit

| Android feature | iOS status |
|---|---|
| ESP/boxes/lines | Not implemented |
| Skeleton | Not implemented |
| World-to-screen math | Portable helper implemented |
| Invulnerability/stamina | Not implemented |
| Fly/water/jump/vehicles | Not implemented |
| Time controls | Not implemented |
| Chat/RakNet/RPC | Not remapped |
| Aimbot/damage/bot functions | Not remapped |

## IPA and signing

An IPA is created only when the original `BrBase.app` exists and passes executable validation.
Unsigned packaging produces a ZIP-shaped IPA that is not installable on a normal iOS device.
Installation requires Apple signing and a matching provisioning profile. Secrets are supplied only through GitHub Actions secrets and are not written to the repository or logs.


## Verification update (2026-12-19)

- Repository branch audited: `features/ios-client`; source contains the original Android arm64 implementation and a separate iOS framework source tree.
- `BlackRussia/BrBase.app` is present in the branch tree. The bundle includes its original Info.plist, executable path, app resources, and code-signature directory. The import workflow completed successfully (run 50468850779).
- The current iOS Actions run (50470039277) ended as `action_required`; it did not produce a build result or artifact. This is an approval/runner gate, not evidence of a compiler failure.
- The iOS component is currently a small host API: feature-bit gating, a matrix world-to-screen helper, and dyld main-image-name/address discovery. It is not an injected game module and does not yet render an overlay or bind to BrBase game objects.
- The native test covers initialization, feature gating, identity-matrix projection, invalid viewports and world coordinates, zero-`w`, out-of-frustum points, and shutdown behavior.
- IPA verification requires arm64 for both app and framework, expected bundle metadata, framework presence, and a valid signature when a real signing identity is present. It does not claim runtime linkage until the BrBase Mach-O exposes verified symbols.
- Security finding: the imported app Info.plist contains a credential-like CDN field. Because the repository is public, treat that value as exposed and rotate it with the service owner. The original app bundle is left untouched; do not copy the credential into new source files, logs, or documentation. Packaging must not be represented as security-clean until this is remediated.
- No Android game hook, RakNet/RPC hook, Metal rendering callback, ESP, skeleton, player/world mutation, or gameplay feature is verified on iOS. These remain explicitly unimplemented.


## Native floating menu prototype (2026-12-20)

- Added `IOS/OneShotFloatingMenu.mm`: UIKit floating `OS` bubble, drag gesture, in-game-style panel, and placeholder feature rows.
- Added the source to `scripts/build-ios-component.sh` and linked UIKit/Objective-C runtime.
- Framework constructor requests the floating menu when the framework is loaded into an active BrBase process.
- Current toggles are disabled placeholders; this is UI-only and does not activate Android cheat logic.
- **Not yet integrated into BrBase executable:** `scripts/package-ipa.sh` currently copies the framework into `BrBase.app/Frameworks` but does not add an `LC_LOAD_DYLIB` command to the `BrBase` Mach-O. The stock app therefore will not load the framework just because it is present. No working overlay-in-game IPA is claimed until the app executable is patched/linked, re-signed, and runtime tested.


## Runtime overlay packaging update (2026-12-20)

- The iOS packaging path now adds an explicit `LC_LOAD_DYLIB` dependency for `@rpath/OneShotIOS.framework/OneShotIOS` and ensures `@executable_path/Frameworks` is present in the app's rpaths.
- The packaging step operates on a copy of `BrBase.app`; the repository's original app bundle is not edited in place.
- The build refuses to modify an encrypted Mach-O executable (`cryptid != 0`) rather than emitting a predictably non-working IPA.
- The verification script checks the embedded framework, Mach-O load command, rpath, ARM64 architecture, and encryption state.
- The floating menu now uses a touch-through window outside its own controls and adapts its panel position to landscape/portrait screen bounds.
- Only the two native API switches (overlay API and world-to-screen API) are functional. ESP, vehicle ESP, aim assist, flight, invulnerability, and teleport remain marked `NOT LINKED`: no verified iOS game bridge, offsets, or safe host callbacks are present. No gameplay feature is claimed to work.
- An IPA without a valid Apple signing identity and provisioning profile remains unsigned and is not installable as-is on a normal iOS device.
