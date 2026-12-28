#!/bin/sh
# Xcode Cloud يشغّله لحاله بعد تنزيل الكود: يحمّل Flutter ويجهّز المشروع قبل البناء.
# المكتبات بـ Swift Package Manager (لا Podfile). نسخة Flutter نفس .github/workflows/testflight.yml
set -e
git clone --depth 1 -b 3.50.1 https://github.com/flutter/flutter.git "$HOME/flutter"
export PATH="$HOME/flutter/bin:$PATH"
cd "$CI_PRIMARY_REPOSITORY_PATH"
flutter precache --ios
flutter pub get
flutter build ios --release --config-only
