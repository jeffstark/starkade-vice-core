#!/bin/bash
# Builds libretro cores for iOS arm64 and wraps each as an embeddable .framework.
# Usage: ./build-cores.sh [core ...]   (no args = all)
set -u
ROOT="$(cd "$(dirname "$0")" && pwd)"
SRC="$ROOT/src"; OUT="$ROOT/out"; LOG="$ROOT/logs"
mkdir -p "$OUT" "$LOG"
export IOSSDK="$(xcrun --sdk iphoneos --show-sdk-path)"
export MIN_IOS=17.0
J=$(sysctl -n hw.ncpu)

# Pinned sources (repo commit dir). PPSSPP needs submodules.
# App Store rule: only cores whose licenses allow free redistribution, including commercial (GPL, MIT, BSD, zlib, MPL,
# Artistic, public domain). Never a "non-commercial only" core: Snes9x, Genesis Plus GX, PicoDrive, fMSX and Opera were
# removed for that, and CAPSImage (Amiga/Atari ST .ipf disks) is left out of PUAE and Hatari for the same reason.
# PUAE reads .ipf disks with our own reader in ipf/ instead (see the puae case).
SOURCES="
https://github.com/libretro/mesen.git 0102910c39ad1a62bc3f784466f3f67ca9eae335 mesen
https://github.com/libretro/dolphin.git ef51acdf9160f57da0222c2f9a705b685b5690a5 dolphin
https://github.com/libretro/beetle-pce-fast-libretro.git 2de1ce1c3f237b161c126c54ba407990bb86d1e9 beetle-pce-fast-libretro
https://github.com/mgba-emu/mgba.git 26b7884bc25a5933960f3cdcd98bac1ae14d42e2 mgba
https://github.com/JesseTG/melonds-ds.git f394adbacb5722ee97c1b37c8064da9a25818310 melonds-ds
https://github.com/libretro/pcsx_rearmed.git 7b0e8f8fadfbce3d170d195b9d9eecaabfa08c8e pcsx_rearmed
https://github.com/libretro/mupen64plus-libretro-nx.git 15bada85906593376e8fd697f1b0b3af3a20f512 mupen64plus-libretro-nx
https://github.com/hrydgard/ppsspp.git 30ac244e064748164c2ea4a135a597761aa1ab63 ppsspp
https://github.com/libretro/prosystem-libretro.git 8a88014287c7a01cd568067e5a557d0a2b2a051f prosystem
https://github.com/libretro/libretro-handy.git bc55d462f0b2d6b073ea93dc552ebd73cec60fd1 handy
https://github.com/libretro/beetle-ngp-libretro.git a50d5ac288a81f2104ddf43195a4efdd15c72227 beetle-ngp
https://github.com/libretro/beetle-vb-libretro.git d5ae54c8e23b573a3b34e888b2d48a588027e92c beetle-vb
https://github.com/libretro/libretro-atari800.git 4e7fbc73765c1a9670c7506616046ad1d4ccda51 atari800
https://github.com/libretro/FreeIntv.git ef3e0fe322bec62a7f916c0bb0834c08c348d0b4 freeintv
https://github.com/libretro/libretro-o2em.git 679d6fec04963f6e70a7ec217e3d0ebb1fe472fc o2em
https://github.com/libretro/libretro-vecx.git dccff5402a16d1ea7c112095a8e42632bf149506 vecx
https://github.com/libretro/potator.git 227c5f6f3ce74d32e9002ce24c1420288559a860 potator
https://github.com/libretro/gw-libretro.git 91d599b951e7bfe7e040347f58667cba20074adc gw
https://github.com/libretro/FreeChaF.git 76c7a84f1f7e80f3e6f2bba96fe100cb24e99124 freechaf
https://github.com/libretro/PokeMini.git 132111b76343559860532a1ccc094f93f1ed5650 pokemini
https://github.com/libretro/SameDuck.git 040e19c379f00dae10afe0eb0c1b2b019b985bbe sameduck
https://github.com/libretro/arduous.git 831b83e67ad46e8c86b8165649ff81bc6fc6c157 arduous
https://github.com/libretro/libretro-uae.git d366f77c60e5a5f059f129cc3773d3048306083b puae
https://github.com/libretro/vice-libretro.git 76cde0b2cc4e52106618f2cc5d9d1112d9205c89 vice
https://github.com/libretro/hatari.git 4edc56f4e2add886ed5406854d12f95fdfdf67b6 hatari
https://github.com/libretro/libretro-cap32.git 06ad0da5d003ab8f2359300ebce4cf31d4c55b6e cap32
https://github.com/azahar-emu/azahar.git 11eceda5e0e682a1f44e396bf954a1b9137097ca azahar
https://github.com/Clownacy/clownmdemu-libretro.git 0516abe5cfcaf281a6c66684413e615572544dcc clownmdemu-libretro
https://github.com/libretro/SameBoy.git aa158a889a48b538a0302873704a34577c8eb67d SameBoy
https://github.com/skylersaleh/SkyEmu.git 14fa65eaa0dca91c4d3f5de188a342ff14645c11 SkyEmu
https://github.com/libretro/swanstation.git 631f0fb31b809e0f889d7c551fe695788e39c1d3 swanstation
https://github.com/libretro/beetle-saturn-libretro.git 7126d65b83b65b4316736434ecca2f5ff4f1a3dd beetle-saturn
https://github.com/flyinghead/flycast.git 12a7f18b81c0c7dc2e52c29b6615c7fe0d496ee5 flycast
https://github.com/floooh/chips.git 7ef8776f637a6424ac615da64de6b968b06de791 chips
https://github.com/EasyRPG/Player.git a99ca834b8560f6a39a4df5de2d3972523ba2f30 easyrpg-player
https://github.com/EasyRPG/liblcf.git 6854310c3432e553fd4ae672ce861899c80c3bd0 liblcf
https://github.com/pnggroup/libpng.git 3061454d980de7d53608f594194cfac722721d2a libpng
https://gitlab.freedesktop.org/pixman/pixman.git 9cc163c9da0fb4da430641715313d95a6ec466d9 pixman
https://github.com/libexpat/libexpat.git f31adfd584b7f6c50bbf4d22eb928538ffc9145a libexpat
https://github.com/fmtlib/fmt.git 407c905e45ad75fc29bf0f9bb7c5c2fd3475976f fmt
https://github.com/benhoyt/inih.git 26254ee9de7681f8825433415443e7116ff24b98 inih
https://github.com/xiph/ogg.git be05b13e98b048f0b5a0f5fa8ce514d56db5f822 ogg
https://github.com/xiph/vorbis.git 0657aee69dec8508a0011f47f3b69d7538e9d262 vorbis
https://github.com/xiph/speexdsp.git 1b28a0f61bc31162979e1f26f3981fc3637095c8 speexdsp
https://github.com/libretro/mame.git cc989eb6a2682f4f49ed968cfe24176714c933bf mame
https://github.com/libretro/Mesen-S.git 9e4fdeb9b336470bc96beb8765b2e79c86a2da1e Mesen-S
https://github.com/drhelius/Gearsystem.git 684908d266fc1fdb1f9835f4c3f06d0a32b3a581 Gearsystem
https://github.com/drhelius/Gearcoleco.git c97dbf51e6ab00bd6348cf7846d2c8b14c405692 gearcoleco
https://github.com/libretro/stella2014-libretro.git 7d1361e407e63f29e52892655069e5fb4096e691 stella2014
https://github.com/libretro/blueMSX-libretro.git 75de53a3c851e1e951f09add6b59314cdf06b46b blueMSX-libretro
https://github.com/libgme/game-music-emu.git f0d9517c5c3e0b712f553baa62e213336587d52e game-music-emu
"

# Fetch missing sources at their pinned commits and apply local patches.
fetch() {
  echo "$SOURCES" | while read -r url rev dir; do
    [ -z "$url" ] || [ -d "$SRC/$dir" ] && continue
    git init -q "$SRC/$dir" && git -C "$SRC/$dir" remote add origin "$url"
    git -C "$SRC/$dir" fetch -q --depth 1 origin "$rev" && git -C "$SRC/$dir" checkout -q FETCH_HEAD
    [ -f "$SRC/$dir/.gitmodules" ] && git -C "$SRC/$dir" submodule update -q --init --recursive --depth 1
    # The current iOS SDK defines TARGET_OS_MAC; old zlib/libpng copies then take the classic-Mac-OS path.
    grep -rl "defined(TARGET_OS_MAC)" "$SRC/$dir" --include=*.h 2>/dev/null | \
      xargs sed -i '' 's/defined(TARGET_OS_MAC)/(defined(TARGET_OS_MAC) \&\& !defined(__APPLE__))/g' 2>/dev/null
  done
}

# Wrap a dylib as Frameworks/<name>.framework so Xcode embeds + signs it.
wrap() {
  local name="$1" dylib="$2" fw="$OUT/$1.framework"
  rm -rf "$fw"; mkdir -p "$fw"
  cp "$dylib" "$fw/$name"
  # Some makefiles stamp the SDK version as the minimum (SameBoy said iOS 27.2); App Store builds reject a framework
  # whose binary needs a newer iOS than its Info.plist says.
  xcrun vtool -arch arm64 -set-build-version ios "$MIN_IOS" "$(xcrun --sdk iphoneos --show-sdk-version)" -replace -output "$fw/$name" "$fw/$name"
  install_name_tool -id "@rpath/$name.framework/$name" "$fw/$name"
  cat > "$fw/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>$name</string>
<key>CFBundleIdentifier</key><string>me.stark.rommduo.core.$name</string>
<key>CFBundleName</key><string>$name</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleSupportedPlatforms</key><array><string>iPhoneOS</string></array>
<key>MinimumOSVersion</key><string>$MIN_IOS</string>
</dict></plist>
EOF
  echo "OK $name ($(du -h "$fw/$name" | cut -f1))"
}

# PATCH_ONLY=1 stops each core after its changes are applied, before it compiles (publish-source.sh).
# make-based core: name dir makefile [extra make args]
mk() {
  local name="$1" dir="$2" mf="$3"; shift 3
  [ -z "${PATCH_ONLY:-}" ] || return 0
  ( cd "$SRC/$dir" && make -f "$mf" clean >/dev/null 2>&1
    make -f "$mf" platform=ios-arm64 -j"$J" "$@" ) > "$LOG/$name.log" 2>&1
  local lib; lib=$(find "$SRC/$dir" -maxdepth 2 -name "*_libretro_ios.dylib" | head -1)
  [ -n "$lib" ] && wrap "$name" "$lib" || echo "FAIL $name (see logs/$name.log)"
}

# cmake-based core: name dir libglob [cmake args]
cm() {
  local name="$1" dir="$2" glob="$3"; shift 3
  [ -z "${PATCH_ONLY:-}" ] || return 0
  local b="$SRC/$dir/build-ios"
  ( rm -rf "$b" && cmake -S "$SRC/$dir" -B "$b" -G Ninja \
      -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_ARCHITECTURES=arm64 \
      -DCMAKE_OSX_DEPLOYMENT_TARGET=$MIN_IOS -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DCMAKE_BUILD_TYPE=Release "$@" \
    && cmake --build "$b" -j"$J" ) > "$LOG/$name.log" 2>&1
  local lib; lib=$(find "$b" -name "$glob" | head -1)
  [ -n "$lib" ] && wrap "$name" "$lib" || echo "FAIL $name (see logs/$name.log)"
}

build() {
  case "$1" in
    mesen)     mk mesen mesen/Libretro Makefile ;;
    mesens)    mk mesens Mesen-S/Libretro Makefile ;;
    gearsystem) mk gearsystem Gearsystem/platforms/libretro Makefile ;;
    gearcoleco) mk gearcoleco gearcoleco/platforms/libretro Makefile ;;
    stella)    mk stella stella2014 Makefile ;;
    bluemsx)   mk bluemsx blueMSX-libretro Makefile.libretro ;;
    pce)       mk pce beetle-pce-fast-libretro Makefile ;;
    melonds)   # melonDS DS (GPL-3.0): the maintained DS core, with the real microphone for games that listen. Software
               # renderer only; networking stays on (its config code doesn't build without it).
               # Its CMake makes a loadable bundle (MH_BUNDLE); App Store validation refuses one inside a .framework, so link a dylib.
               cm melonds melonds-ds "melondsds_libretro.dylib" -DENABLE_JIT=OFF -DENABLE_OPENGL=OFF \
                  "-DCMAKE_SHARED_MODULE_CREATE_CXX_FLAGS=-dynamiclib -Wl,-headerpad_max_install_names" ;;
    flycast)   # Dreamcast, GPL-2.0. TARGET_NO_REC: interpreters only (iOS allows no JIT). IOS: libretro-common's GLES headers.
               cm flycast flycast "flycast_libretro.dylib" -DLIBRETRO=ON -DUSE_VULKAN=OFF -DUSE_OPENMP=OFF -DUSE_LUA=OFF -DUSE_BREAKPAD=OFF \
                  "-DCMAKE_CXX_FLAGS=-DTARGET_NO_REC -DIOS" "-DCMAKE_C_FLAGS=-DTARGET_NO_REC -DIOS" ;;
    saturn)    mk saturn beetle-saturn Makefile IOSSDK="$IOSSDK" ;;  # Sega Saturn (Mednafen), GPL-2.0; interpreter only, so no JIT needed
    pcsx)      mk pcsx pcsx_rearmed Makefile.libretro DYNAREC= ;;
    mupen)     mk mupen mupen64plus-libretro-nx Makefile ;;
    mgba)      cm mgba mgba "mgba_libretro*.dylib" -DBUILD_LIBRETRO=ON -DBUILD_QT=OFF -DBUILD_SDL=OFF \
                 -DUSE_FFMPEG=OFF -DUSE_ZLIB=OFF -DUSE_PNG=OFF -DUSE_LIBZIP=OFF -DUSE_SQLITE3=OFF -DUSE_ELF=OFF \
                 -DUSE_LZMA=OFF -DUSE_EPOXY=OFF -DUSE_DISCORD_RPC=OFF -DBUILD_SHARED=OFF -DBUILD_STATIC=OFF \
                 -DSKIP_LIBRARY=ON -DENABLE_SCRIPTING=OFF -DUSE_LUA=OFF -DUSE_JSON_C=OFF -DUSE_EDITLINE=OFF ;;
    ppsspp)    [ -z "${PATCH_ONLY:-}" ] || return 0
               local b="$SRC/ppsspp/build-ios"
               ( rm -rf "$b" && cmake -S "$SRC/ppsspp" -B "$b" -G Ninja -DCMAKE_TOOLCHAIN_FILE="$SRC/ppsspp/cmake/Toolchains/ios.cmake" \
                   -DLIBRETRO=ON -DCMAKE_BUILD_TYPE=Release -DUSE_DISCORD=OFF -DUSE_MINIUPNPC=OFF \
                 && cmake --build "$b" -j"$J" --target ppsspp_libretro ) > "$LOG/ppsspp.log" 2>&1
               lib=$(find "$b" -name "ppsspp_libretro*.dylib" | head -1)
               [ -n "$lib" ] && wrap ppsspp "$lib" || echo "FAIL ppsspp" ;;
    dolphin)   # GameCube and Wii (GPL-2.0-or-later). The patch adds a Metal path: Starkade hands the core a CAMetalLayer
               # (environment call 0x15354) and Dolphin's own Metal renderer draws into it; the Metal backend is opened up
               # for libretro and iOS. Cached interpreter (no JIT). Without Vulkan, the GBA link (mGBA) or curl's pipe2
               # (iOS 27 only), with LTO. fmt's consteval is off for the current compiler.
               grep -q 'STARKADE_GET_METAL_LAYER' "$SRC/dolphin/Source/Core/DolphinLibretro/Common/Globals.h" \
                 || git -C "$SRC/dolphin" apply "$ROOT/patches/dolphin-starkade-metal.patch" || { echo "dolphin metal patch failed"; exit 1; }
               # Profile-guided: pgo/dolphin.profdata is real play recorded on the M4 iPad (F-Zero GX's race, Super Monkey
               # Ball, New Super Mario Bros. Wii 1-1) with a -DSTARKADE_PGO_GEN -fprofile-instr-generate build of this
               # source. It cut the frame time about a fifth (F-Zero on the A19 Apple TV: 50 to 60 fps, 2026-12-04).
               # Re-record it after moving the Dolphin pin (out-of-date counts are only a warning, but help less).
               PGO="$ROOT/pgo/dolphin.profdata"
               cm dolphin dolphin "dolphin_libretro*.dylib" -DLIBRETRO=ON -DENABLE_VULKAN=OFF -DUSE_MGBA=OFF -DENABLE_LTO=ON \
                 -DHAVE_PIPE2=0 -DIPHONEOS=1 "-DCMAKE_CXX_FLAGS=-DFMT_CONSTEVAL= -fprofile-instr-use=$PGO -Wno-profile-instr-unprofiled -Wno-profile-instr-out-of-date" \
                 "-DCMAKE_C_FLAGS=-fprofile-instr-use=$PGO -Wno-profile-instr-unprofiled" "-DCMAKE_SHARED_LINKER_FLAGS=-fprofile-instr-use=$PGO" ;;
    citra)     # amiibo: the app writes a figure's dump (read over NFC) to <system>/amiibo.bin; the patch hands it to the game.
               grep -q 'amiibo.bin' "$SRC/azahar/src/citra_libretro/citra_libretro.cpp" || git -C "$SRC/azahar" apply "$ROOT/patches/azahar-amiibo.patch" \
                 || { echo "azahar amiibo patch failed"; exit 1; }
               # Vulkan through MoltenVK (VulkanHost.c): MoltenVK fails pipelines that turn primitive restart off.
               grep -q 'MVK_RESTART' "$SRC/azahar/src/video_core/renderer_vulkan/vk_common.h" || git -C "$SRC/azahar" apply "$ROOT/patches/azahar-moltenvk-restart.patch" \
                 || { echo "azahar MoltenVK patch failed"; exit 1; }
               # The two screens apart by the open Duo's crease (option citra_screen_gap; Azahar's libretro core had none).
               grep -q 'citra_screen_gap' "$SRC/azahar/src/citra_libretro/core_settings.cpp" || git -C "$SRC/azahar" apply "$ROOT/patches/azahar-screen-gap.patch" \
                 || { echo "azahar screen gap patch failed"; exit 1; }
               cm citra azahar "*_libretro*.dylib" -DENABLE_LIBRETRO=ON -DENABLE_TESTS=OFF -DCITRA_USE_PRECOMPILED_HEADERS=OFF \
                 -DENABLE_OPT=OFF -DENABLE_QT=OFF -DENABLE_SDL2=OFF -DENABLE_ROOM=OFF -DENABLE_WEB_SERVICE=OFF ;;
    prosystem) # The 7800 BIOS only shows the logo and checks the cartridge's signature, and with it the screen stayed black
               # (Joust, 2026-11-25); without it games boot straight in. Never load it.
               sed -i '' 's/   if (bios_Load(biospath))/   if (0 \&\& bios_Load(biospath))/' "$SRC/prosystem/core/libretro.c"
               grep -q '0 && bios_Load' "$SRC/prosystem/core/libretro.c" || { echo "prosystem BIOS patch failed"; exit 1; }
               mk prosystem prosystem Makefile ;;
    handy)     mk handy handy Makefile ;;
    ngp)       mk ngp beetle-ngp Makefile ;;
    vb)        mk vb beetle-vb Makefile ;;
    atari800)  mk atari800 atari800 Makefile ;;
    freeintv)  mk freeintv freeintv Makefile ;;
    o2em)      mk o2em o2em Makefile ;;
    vecx)      mk vecx vecx Makefile ;;
    potator)   mk potator potator/platform/libretro Makefile ;;
    gw)        mk gw gw Makefile ;;
    freechaf)  mk freechaf freechaf Makefile ;;
    pokemini)  mk pokemini pokemini Makefile.libretro ;;
    sameduck)  mk sameduck sameduck/libretro Makefile ;;
    arduous)   cm arduous arduous "arduous_libretro*.dylib" ;;
    sameboy)   # Tilt cartridges (Kirby Tilt 'n' Tumble) read libretro's accelerometer, and a Game Boy Printer sits on the link
               # port, its pages written to <system>/Prints for the app: neither was in the core.
               grep -q print_page "$SRC/SameBoy/libretro/libretro.c" || git -C "$SRC/SameBoy" apply "$ROOT/patches/sameboy.patch" \
                 || { echo "sameboy patch failed"; exit 1; }
               # Link Cable: a second Game Boy joins the running one (starkade_link).
               grep -q starkade_link "$SRC/SameBoy/libretro/libretro.c" || git -C "$SRC/SameBoy" apply "$ROOT/patches/sameboy-link.patch" \
                 || { echo "sameboy link patch failed"; exit 1; }
               # Game Boy Camera: frames from the app's camera (libretro camera interface); the core had only noise.
               grep -q starkade_camera "$SRC/SameBoy/libretro/libretro.c" || git -C "$SRC/SameBoy" apply "$ROOT/patches/sameboy-camera.patch" \
                 || { echo "sameboy camera patch failed"; exit 1; }
               # libretro's 2020 start-up ROM leaves a white block over Game Boy games in Game Boy Color colors on this
               # SameBoy (it clears the screen from memory the newer emulation reads as 0xFF): back to the one before it.
               ! git -C "$SRC/SameBoy" diff --quiet -- BootROMs/prebuilt/cgb_boot.bin || git -C "$SRC/SameBoy" apply "$ROOT/patches/sameboy-boot.patch" \
                 || { echo "sameboy boot patch failed"; exit 1; }
               mk sameboy SameBoy/libretro Makefile ;;
    skyemu)    # Nintendo DS (and GB/GBA), MIT, with a BSD replacement DS BIOS built in. Only its libretro core is built.
               local b="$SRC/SkyEmu/build-ios"
               ( rm -rf "$b" && cmake -S "$SRC/SkyEmu" -B "$b" -G Ninja -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_ARCHITECTURES=arm64 \
                   -DCMAKE_OSX_DEPLOYMENT_TARGET=$MIN_IOS -DCMAKE_BUILD_TYPE=Release -DRETRO_CORE_ONLY=ON -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
                 && cmake --build "$b" -j"$J" --target skyemu_libretro ) > "$LOG/skyemu.log" 2>&1
               lib=$(find "$b" -name "skyemu_libretro*.dylib" | head -1)
               [ -n "$lib" ] && wrap skyemu "$lib" || echo "FAIL skyemu (see logs/skyemu.log)" ;;  # Game Boy / Color, MIT, with its own open boot ROMs
    ares)      # ares (ISC) with Starkade's adapter; see build-ares.sh. Its own source checkout, not in SOURCES.
               [ -d "$SRC/ares" ] || git clone -q --depth 1 https://github.com/ares-emulator/ares.git "$SRC/ares"
               "$ROOT/build-ares.sh" > "$LOG/ares.log" 2>&1 && wrap ares "$SRC/ares/build-ios/ares_libretro_ios.dylib" || echo "FAIL ares (see logs/ares.log)" ;;
    clownmd)   mk clownmd clownmdemu-libretro Makefile ;;
    chips)     # C64 and VIC-20 (zlib, floooh/chips) with Starkade's adapter in chips-libretro/. Single file, no makefile.
               xcrun -sdk iphoneos clang -arch arm64 -miphoneos-version-min=$MIN_IOS -O2 -dynamiclib \
                 -I"$SRC/chips" -I"$ROOT/chips-libretro" -o "$SRC/chips/chips_libretro_ios.dylib" "$ROOT/chips-libretro/chips_libretro.c" \
                 > "$LOG/chips.log" 2>&1 && wrap chips "$SRC/chips/chips_libretro_ios.dylib" || echo "FAIL chips (see logs/chips.log)" ;;
    puae)      # .ipf disks: our own reader (ipf/, BSD-3-Clause, a C port of MAME's ipf_dsk.cpp) is compiled in behind
               # PUAE's caps.c, and its header replaces PUAE's copy of the SPS one. capsimg=1 makes caps.c call it
               # directly instead of looking for the SPS capsimg library, which is never used. Test: ipf/ipftest.sh.
               cp "$ROOT/ipf/ipf_caps.c" "$ROOT/ipf/capsimage.h" "$SRC/puae/sources/src/caps/"
               grep -q 'caps/ipf_caps.c' "$SRC/puae/Makefile.common" || \
                 perl -pi -e 's|^(\s*\$\(EMU\)/caps/caps\.c \\\n)|$1\t\$(EMU)/caps/ipf_caps.c \\\n|' "$SRC/puae/Makefile.common"
               grep -q 'caps/ipf_caps.c' "$SRC/puae/Makefile.common" || { echo "puae IPF patch failed"; exit 1; }
               # Built this way, caps.c took four new image handles on every disk load (its "already set up" check is
               # only in the capsimg-loading path), so the third load ran out and the disk never appeared.
               grep -q 'if (init) return 1;' "$SRC/puae/sources/src/caps/caps.c" || \
                 perl -pi -e 's|^(\s*)init = 1;$|$1if (init) return 1;\n$1init = 1;|' "$SRC/puae/sources/src/caps/caps.c"
               grep -q 'if (init) return 1;' "$SRC/puae/sources/src/caps/caps.c" || { echo "puae caps init patch failed"; exit 1; }
               mk puae puae Makefile capsimg=1 ;;
    vice)      mk vice vice Makefile EMUTYPE=x64sc ;;
    plus4)     mk plus4 vice Makefile EMUTYPE=xplus4 ;;
    hatari)    # A MODULE links with -bundle, which the App Store rejects; build the core as a plain dylib.
               sed -i '' 's/set(LIBRETRO_TYPE MODULE)/set(LIBRETRO_TYPE SHARED)/' "$SRC/hatari/src/CMakeLists.txt"
               # Its CPU loop restarts every frame and logged "m68k_run_1_ce" each time: 50 log lines a second.
               sed -i '' '/Log_Printf(LOG_DEBUG, "m68k_run_1_ce\\n");/d' "$SRC/hatari/src/cpu/newcpu.c"
               ! grep -q 'Log_Printf(LOG_DEBUG, "m68k_run_1_ce' "$SRC/hatari/src/cpu/newcpu.c" || { echo "hatari log patch failed"; exit 1; }
               # .ipf disks: with no SPS capsimg library (never used; CapsImage is switched off below) Hatari reads them
               # with its own src/floppies/ipf_dsk.c (BSD-3-Clause, from MAME's). The patch fixes that reader: saving a
               # state no longer loses the disk, the first sector after the write splice is found again, tracks missing
               # from the image read as unformatted, weak bits change on every read, and read-sector passes over a
               # second ID field before the data. Test: ipf/sttest.sh.
               grep -q 'The splice stays clean' "$SRC/hatari/src/floppies/ipf_dsk.c" || git -C "$SRC/hatari" apply "$ROOT/patches/hatari-ipf.patch" \
                 || { echo "hatari IPF patch failed"; exit 1; }
               # A US TOS 1.x starts at 60 Hz, where many European games hang; core option hatari_tos_pal (on by
               # default) starts it at 50 Hz.
               grep -q hatari_tos_pal "$SRC/hatari/src/retro/options.c" || git -C "$SRC/hatari" apply "$ROOT/patches/hatari-tos-pal.patch" \
                 || { echo "hatari TOS patch failed"; exit 1; }
               cm hatari hatari "*hatari_libretro*.dylib" -DIOS=ON -DCMAKE_SYSTEM_PROCESSOR=arm64 -DENABLE_LIBRETRO=ON -DENABLE_HATARI=OFF -DENABLE_TOOLS=OFF -DENABLE_STATIC_ZLIB=ON -DENABLE_STATIC_CAPSIMAGE=OFF -DCMAKE_DISABLE_FIND_PACKAGE_CapsImage=ON -DCMAKE_SHARED_MODULE_CREATE_C_FLAGS=-dynamiclib -DCMAKE_SHARED_MODULE_CREATE_CXX_FLAGS=-dynamiclib ;; # a dylib, not a bundle: App Store builds may not contain bundles
    cap32)     mk cap32 cap32 Makefile ;;
    swanstation) # No JIT on iOS: default the CPU to the cached interpreter (the recompiler stays selectable).
               sed -i '' '/"swanstation_CPU_ExecutionMode"/,/^   "Recompiler"},/s/^   "Recompiler"},/   "CachedInterpreter"},/' \
                 "$SRC/swanstation/src/libretro/libretro_core_options.h"
               # Hands the app the 3D shapes a game draws, for celebrations with the character you play (App/Emulation/ShapeGrab.c).
               [ -f "$SRC/swanstation/src/core/shape_tap.cpp" ] || git -C "$SRC/swanstation" apply "$ROOT/patches/swanstation-shapes.patch" \
                 || { echo "swanstation shapes patch failed"; exit 1; }
               # The iOS sandbox refuses shm_open, so guest RAM would fail to allocate ("core rejected the game"):
               # back the shared mapping with an unlinked temp file instead.
               perl -0pi -e 's/#if defined\(__APPLE__\)\n  m_shmem_fd = shm_open\(file_mapping_name.c_str\(\)[^\n]*\n/#if defined(__APPLE__)\n  { std::string p = std::string(getenv("TMPDIR") ? getenv("TMPDIR") : "\/tmp\/") + "\/swanstation.XXXXXX"; m_shmem_fd = mkstemp(p.data()); if (m_shmem_fd >= 0) unlink(p.c_str()); }\n/' \
                 "$SRC/swanstation/src/common/memory_arena.cpp"
               grep -q mkstemp "$SRC/swanstation/src/common/memory_arena.cpp" || { echo "swanstation shm patch failed"; exit 1; }
               # Its OpenGL buffers were reallocated on every batch, half of a frame's time in Tony Hawk's Pro Skater 2.
               grep -q RingStreamBuffer "$SRC/swanstation/src/common/gl/stream_buffer.cpp" || git -C "$SRC/swanstation" apply "$ROOT/patches/swanstation.patch" \
                 || { echo "swanstation buffer patch failed"; exit 1; }
               cm swanstation swanstation "swanstation_libretro*.dylib" ;;
    easyrpg)   # RPG Maker 2000/2003 (EasyRPG Player, GPL-3) and its static dependencies; see build-easyrpg.sh.
               # ucsdet_* and unorm2_getNFKCInstance are private in libicucore (App Store ITMS-90338): on Apple, liblcf detects
               # encodings and normalizes with CoreFoundation instead.
               grep -q kCFStringNormalizationFormKC "$SRC/liblcf/src/reader_util.cpp" || git -C "$SRC/liblcf" apply "$ROOT/patches/liblcf-apple-public-api.patch" \
                 || { echo "liblcf patch failed"; exit 1; }
               [ -z "${PATCH_ONLY:-}" ] || return 0
               "$ROOT/build-easyrpg.sh" > "$LOG/easyrpg.log" 2>&1 && wrap easyrpg "$SRC/easyrpg-player/build-ios/easyrpg_libretro.dylib" || echo "FAIL easyrpg (see logs/easyrpg.log)" ;;
    mame)      # Arcade (MAME: GPL-2.0 as a whole, every file in it GPL-2.0-or-later or freer). Only the boards in
               # mame-arcade.flt (2D and early 3D boards that play from chips alone): all of MAME is several times larger. No recompilers (iOS allows
               # no JIT): NOASM picks its C interpreters. After changing the commit or the list, run Tools/make-arcade-sets.py.
               grep -q "Starkade: Esc only" "$SRC/mame/src/osd/libretro/retromain.cpp" || git -C "$SRC/mame" apply "$ROOT/patches/mame.patch" \
                 || { echo "mame patch failed"; exit 1; }
               cp "$ROOT/mame-arcade.flt" "$SRC/mame/starkade.flt"   # it must be inside MAME's tree, or the last step fails
               [ -z "${PATCH_ONLY:-}" ] || return 0
               ( cd "$SRC/mame" && make -f Makefile.libretro platform=ios-arm64 SUBTARGET=starkade -j"$J" \
                   BUILDFLAGS="REGENIE=1 VERBOSE= NOWERROR=1 OSD=retro NO_USE_MIDI=1 NO_USE_PORTAUDIO=1 CONFIG=libretro PYTHON_EXECUTABLE=python3 NOASM=1 OPTIMIZE=2 SOURCEFILTER=starkade.flt" \
               ) > "$LOG/mame.log" 2>&1
               local lib; lib=$(find "$SRC/mame" -maxdepth 1 -name "*_libretro_ios.dylib" | head -1)
               [ -n "$lib" ] && strip -x "$lib" && wrap mame "$lib" || echo "FAIL mame (see logs/mame.log)" ;;
    gme)       # game-music-emu (LGPL-2.1): chiptune soundtracks (SPC, VGM, NSF, GBS, HES, KSS, AY, SAP). Not a core: the
               # music player loads it with dlopen. A separate dynamic library, so it can be swapped out as the LGPL asks.
               [ -z "${PATCH_ONLY:-}" ] || return 0
               rm -rf "$SRC/game-music-emu/build-ios"
               cmake -S "$SRC/game-music-emu" -B "$SRC/game-music-emu/build-ios" -G Ninja -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_ARCHITECTURES=arm64 \
                 -DCMAKE_OSX_DEPLOYMENT_TARGET="$MIN_IOS" -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=ON -DENABLE_UBSAN=OFF \
                 -DGME_BUILD_TESTING=OFF -DGME_BUILD_EXAMPLES=OFF -DGME_ZLIB=ON -DCMAKE_POLICY_VERSION_MINIMUM=3.5 > "$LOG/gme.log" 2>&1 \
               && cmake --build "$SRC/game-music-emu/build-ios" >> "$LOG/gme.log" 2>&1 \
               && wrap gme "$(ls "$SRC"/game-music-emu/build-ios/gme/libgme.*.dylib | head -1)" || echo "FAIL gme (see logs/gme.log)" ;;
    *) echo "unknown core $1" ;;
  esac
}

[ -n "${SKIP_FETCH:-}" ] || fetch
CORES=("$@"); [ ${#CORES[@]} -eq 0 ] && CORES=(ares sameboy mesen clownmd pce melonds mupen mgba ppsspp prosystem handy ngp vb atari800 freeintv o2em vecx potator freechaf pokemini sameduck arduous puae vice plus4 chips hatari cap32 swanstation easyrpg mame)
for c in "${CORES[@]}"; do build "$c"; done
[ -z "${PATCH_ONLY:-}" ] || exit 0

# Simulator copies: same arm64 code, retagged for the iOS Simulator platform.
mkdir -p "$ROOT/out-sim"
for fw in "$OUT"/*.framework; do
  n=$(basename "$fw" .framework)
  rm -rf "$ROOT/out-sim/$n.framework"; cp -R "$fw" "$ROOT/out-sim/"
  xcrun vtool -arch arm64 -set-build-version iossim 17.0 17.0 -replace -output "$ROOT/out-sim/$n.framework/$n" "$fw/$n"
  plutil -replace CFBundleSupportedPlatforms -json '["iPhoneSimulator"]' "$ROOT/out-sim/$n.framework/Info.plist"
done

"$ROOT/tv-cores.sh"   # Apple TV copies
