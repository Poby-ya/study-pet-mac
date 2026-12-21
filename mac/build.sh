#!/bin/bash
# Builds StudyPet.app (one binary for Apple silicon and Intel Macs) and StudyPet-mac.zip.
# Runs on a Mac with the Xcode command line tools; GitHub Actions runs it (ci/build.yml).
# LF line endings: macOS bash reads a CR as part of the command.
set -euo pipefail
cd "$(dirname "$0")"

rm -rf build
mkdir -p build/StudyPet.app/Contents/MacOS
for arch in arm64 x86_64; do
  swiftc -j 3 -O -swift-version 5 -target "$arch-apple-macos13.0" -o "build/StudyPet-$arch" Sources/*.swift
done
lipo -create -output build/StudyPet.app/Contents/MacOS/StudyPet build/StudyPet-arm64 build/StudyPet-x86_64
mkdir -p build/StudyPet.app/Contents/Resources
cp ../Shared/arcade.json build/StudyPet.app/Contents/Resources/arcade.json
cp ../Shared/customization.json build/StudyPet.app/Contents/Resources/customization.json
cp ../Shared/menu.json build/StudyPet.app/Contents/Resources/menu.json
cp ../Shared/사용\ 설명서.txt build/StudyPet.app/Contents/Resources/help.txt
cp install-mac.sh build/StudyPet.app/Contents/Resources/updater.sh
cp ../web/config.json build/StudyPet.app/Contents/Resources/web-config.json
cp ../Shared/AppIcon.icns build/StudyPet.app/Contents/Resources/AppIcon.icns
# Menus, compact card captions and handwritten notes load fonts from the app's own resources.
cp ../Shared/Galmuri11-Bold.ttf build/StudyPet.app/Contents/Resources/pixel-font.ttf
cp ../Shared/Galmuri9.ttf build/StudyPet.app/Contents/Resources/pixel-font-small.ttf
cp ../Shared/Galmuri11-라이선스.txt build/StudyPet.app/Contents/Resources/pixel-font-license.txt
cp ../Shared/NanumYeonJiCe.ttf build/StudyPet.app/Contents/Resources/note-font.ttf
cp ../Shared/NanumYeonJiCe-라이선스.txt build/StudyPet.app/Contents/Resources/note-font-license.txt
# Finder shows this name; the folder stays StudyPet.app because the updater looks for it.
for lang in ko en; do
  mkdir -p "build/StudyPet.app/Contents/Resources/$lang.lproj"
  printf '"CFBundleDisplayName" = "공부 친구";\n"CFBundleName" = "공부 친구";\n' > "build/StudyPet.app/Contents/Resources/$lang.lproj/InfoPlist.strings"
done
cp Info.plist build/StudyPet.app/Contents/
# Ad-hoc signature: Apple silicon won't run an unsigned binary. Not notarized, which the
# one-line installer gets around (curl downloads carry no quarantine flag).
codesign --force --sign - build/StudyPet.app
(cd build && ditto -c -k --keepParent StudyPet.app StudyPet-mac.zip)
shasum -a 256 build/StudyPet-mac.zip | awk '{print $1}' > build/StudyPet-mac.zip.sha256
echo "Built: $(pwd)/build/StudyPet-mac.zip"
