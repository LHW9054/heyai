#!/bin/zsh
# hey ai 아이폰 앱 빌드
#   ./build.sh sim      → 시뮬레이터용
#   ./build.sh device   → 연결된 아이폰용 (팀 ID 는 Local.xcconfig)
set -e
setopt pipefail
cd "$(dirname "$0")"
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
[ -f Local.xcconfig ] || echo '// 아이폰에 설치하려면: DEVELOPMENT_TEAM = 팀ID' > Local.xcconfig
xcodegen generate --quiet
case "${1:-sim}" in
  sim)    xcodebuild -project HeyAI.xcodeproj -scheme HeyAI -configuration Debug -derivedDataPath build.noindex \
            -destination 'generic/platform=iOS Simulator' build | tail -3 ;;
  device) xcodebuild -project HeyAI.xcodeproj -scheme HeyAI -configuration Debug -derivedDataPath build.noindex \
            -destination 'generic/platform=iOS' -allowProvisioningUpdates build | tail -3 ;;
esac
