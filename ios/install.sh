#!/bin/zsh
# 아이폰에 설치 (무료 계정은 7일마다 다시 실행). 아이폰 잠금을 풀고 연결한 상태에서
set -e
cd "$(dirname "$0")"
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
LIST=$(xcrun devicectl list devices 2>/dev/null)
DEV=$(echo "$LIST" | awk '/physical/ && /iPhone/ && /connected|available/ {for(i=1;i<=NF;i++) if ($i ~ /^[0-9A-F]{8}-[0-9A-F]{16}$/) print $i}' | head -1)
[[ -n "$DEV" ]] || { echo "❌ 아이폰이 안 보여요. 케이블을 연결하고 잠금을 풀어 주세요."; exit 1; }
echo "빌드 중 (1~3분)"; ./build.sh device
APP=build.noindex/Build/Products/Debug-iphoneos/HeyAI.app
xcrun devicectl device install app --device "$DEV" "$APP" >/dev/null
xcrun devicectl device process launch --device "$DEV" --terminate-existing local.heyai.ios >/dev/null 2>&1 || echo "(폰이 잠겨 있어서 자동으로 못 열었어요)"
EXP=$(security cms -D -i "$APP/embedded.mobileprovision" 2>/dev/null | plutil -extract ExpirationDate raw -o - -)
echo "✅ 설치 완료. $(TZ=Asia/Tokyo date -j -u -f '%Y-%m-%dT%H:%M:%SZ' "$EXP" '+%m월 %d일 %H:%M') 까지 쓸 수 있어요."
