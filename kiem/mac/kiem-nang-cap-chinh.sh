#!/usr/bin/env bash
set -euo pipefail
echo "bash $BASH_VERSION" >&2
qa="${1:?thư mục thử}"
[[ "${GITHUB_ACTIONS:-}" == true && "$qa" == "$RUNNER_TEMP/veo-qa-mac-cap-nhat" && "$(stat -f %Su /dev/console)" == runner ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
proof="$qa/minh-chung"
scratch="$qa/lam"
data="$HOME/Library/Application Support/vn.msxgroup.phongdung"
cache="$HOME/Library/Caches/vn.msxgroup.phongdung/cap-nhat/ban-@MOI@.bin"
arch="$(uname -m)"
runtime_arch="$arch"
if [[ "$arch" == arm64 ]]; then runtime_arch=aarch64; fi
runtime="$data/phan-chay-$runtime_arch"
installed="$scratch/Vèo.app"
bin="$installed/Contents/MacOS/msx-phong-dung"
db="$data/phong-dung.db"
old="${2:?gói @CU@}"
new="${3:?gói @MOI@}"
mode="${4:?thay hoặc that}"
[[ "$mode" == thay || "$mode" == that ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
app_pid='' server_pid='' proxy='' hosts_changed=''
fixture="$HOME/Documents/Veo kho Mac thu.mp4"
mkdir -p "$proof" "$scratch/nhac" "$scratch/ban-sao" "$scratch/kho-@SO_MOI@" "$qa/goi/runtime"
ui() { "$scratch/bam-cua-so" "$app_pid" "$@"; }
click() { ui click "$@"; sleep .25; }
capture() { ui capture "$proof/$1.png"; }
chup_may() {
  screencapture -x "$proof/man-hinh-$1.png" || true
  ps -axo pid,ppid,etime,command > "$proof/tien-trinh-$1.txt" || true
}
cleanup() {
  result=$?
  mkdir -p "$proof/su-co"
  find "$HOME/Library/Logs/DiagnosticReports" /Library/Logs/DiagnosticReports -type f \( -iname '*phong-dung*' -o -iname 'V*o*.ips' \) -exec cp {} "$proof/su-co/" \; 2>/dev/null || true
  if [[ "$result" -ne 0 ]]; then
    chup_may loi
    for log in "$scratch"/veo-*.log; do
      if [[ -f "$log" ]]; then grep -HE 'kiểm bản mới|khởi động|bo qua|phần chạy|Error|error|panic' "$log" | tail -30 >> "$proof/veo-log.txt" || true; fi
    done
  fi
  if [[ "$result" -ne 0 && -n "$app_pid" ]]; then
    ui dump 'lỗi' > "$proof/dieu-khien-khi-loi.txt" 2>/dev/null || true
    capture 'loi' || true
    /usr/bin/log show --last 4m --style compact --predicate '(process CONTAINS "WebKit" OR process == "msx-phong-dung") AND (eventMessage CONTAINS[c] "crash" OR eventMessage CONTAINS[c] "terminate")' | tail -90 > "$proof/webkit.log" || true
  fi
  if [[ -n "$app_pid" ]]; then kill "$app_pid" 2>/dev/null || true; fi
  if [[ -n "$server_pid" ]]; then
    kill "$server_pid" 2>/dev/null || true
    wait "$server_pid" 2>/dev/null || true
    if lsof -nP -iTCP:59343 -sTCP:LISTEN; then result=1; fi
  fi
  if [[ -n "$proxy" ]]; then sudo networksetup -setsecurewebproxystate "$proxy" off || true; fi
  if [[ -n "$hosts_changed" ]]; then sudo cp "$scratch/hosts" /etc/hosts; fi
  if [[ -f "$scratch/server.log" ]]; then cp "$scratch/server.log" "$proof/may-chu-thu.log"; fi
  exit "$result"
}
trap cleanup EXIT
[[ ! -e "$data" && ! -e "$fixture" ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
tar -xzf "$old" -C "$scratch"
codesign --verify --deep --strict "$installed"
[[ "$(lipo -archs "$bin")" == "$arch" ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
version() { /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$installed/Contents/Info.plist"; }
hash() { shasum -a 256 "$1" | awk '{print $1}'; }
[[ "$(version)" == '@CU@' ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
old_binary="$(hash "$bin")"
cp "$installed/Contents/Resources/phan-chay.json" "$scratch/goi-cu.json"
tar -xOf "$new" 'Vèo.app/Contents/Resources/phan-chay.json' > "$scratch/goi-moi.json"
jq -sr 'map(.items) | add | unique_by(.tep)[] | [.tep,.sha256]|@tsv' "$scratch/goi-cu.json" "$scratch/goi-moi.json" > "$scratch/goi.tsv"
while IFS=$'\t' read -r name digest; do
  [[ "$name" =~ ^[a-z0-9-]+\.tar\.gz$ ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
  if ! curl -fLsS --retry 1 --max-time 90 "https://github.com/$GITHUB_REPOSITORY/releases/download/phan-chay/$name" -o "$qa/goi/runtime/$name"; then
    gh release download veo-qa-0324-ban-chinh-2 -R "$GITHUB_REPOSITORY" --dir "$qa/goi/runtime" --pattern "$name"
  fi
  [[ "$(hash "$qa/goi/runtime/$name")" == "$digest" ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
done < "$scratch/goi.tsv"
python3 -u -m http.server 59343 --bind 127.0.0.1 --directory "$qa/goi" > "$scratch/server.log" 2>&1 &
server_pid=$!
printf "VEO_QA_SERVER_PID=%s PORT=59343\n" "$server_pid"
for try in {1..25}; do
  if curl -fs 'http://127.0.0.1:59343/' > /dev/null; then break; fi
  kill -0 "$server_pid"
  sleep .2
done
curl -fs 'http://127.0.0.1:59343/' >/dev/null
cp /etc/hosts "$scratch/hosts"
hosts_changed=true
printf '%s\n' '127.0.0.1 srrywxpcxqxuglvsjywg.supabase.co' '::1 srrywxpcxqxuglvsjywg.supabase.co' | sudo tee -a /etc/hosts >/dev/null
sudo dscacheutil -flushcache
sudo killall -HUP mDNSResponder
iface="$(route -n get default | awk '/interface:/ {print $2}')"
proxy="$(networksetup -listnetworkserviceorder | awk -v iface="$iface" '/^\([0-9]+\)/ { service=$0; sub(/^\([0-9]+\) /,"",service) } index($0,"Device: " iface ")") { print service; exit }')"
[[ -n "$proxy" ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
networksetup -getsecurewebproxy "$proxy" | grep -Fx 'Enabled: No'
sudo networksetup -setsecurewebproxy "$proxy" 127.0.0.1 59344
sudo networksetup -setsecurewebproxystate "$proxy" on
mkdir -p "$data" "$HOME/Documents"
printf '[]\n' > "$scratch/nhac/kho-nhac.json"
(umask 077; printf '%s\n' '{"refresh":"veo-qa-khong-phai-token","id":"00000000-0000-4000-8000-000000000026","email":"veo-qa@example.invalid","ten":"Kho thử Mac"}' > "$data/dang-nhap.json")
cp "$qa/qa-upgrade-voice.mp4" "$fixture"
swiftc "$qa/bam-cua-so.swift" -o "$scratch/bam-cua-so"

# Giữ phiên và mẫu giọng trong máy ảo, kể cả khi bản cập nhật tự mở tiến trình.
export VEO_PHAN_CHAY_GOC='http://127.0.0.1:59343/runtime'
export DUNG_KHO_NHAC="$scratch/nhac" DUNG_CHEP_LOI=may DUNG_WHISPER_MODEL="$qa/ggml-base.en-q5_1.bin"
export HTTPS_PROXY='http://127.0.0.1:59344' NO_PROXY='127.0.0.1,localhost'
start_app() {
  PATH=/usr/bin:/bin:/usr/sbin:/sbin "$bin" > "$scratch/veo-$1.log" 2>&1 &
  app_pid=$!
  printf "VEO_QA_APP_PID=%s\n" "$app_pid"
  sleep 2
  kill -0 "$app_pid"
}
app_pids() {
  ps -axo pid=,command= | python3 -c '
import sys, unicodedata
expected = unicodedata.normalize("NFC", sys.argv[1])
for line in sys.stdin:
    row = line.strip().split(None, 1)
    if len(row) != 2: continue
    command = unicodedata.normalize("NFC", row[1])
    if command == expected or command.startswith(expected + " "): print(row[0])
' "$bin"
}
quit_app() {
  ui key-app 12 cmd
  for try in {1..60}; do
    if [[ -z "$(app_pids)" ]]; then app_pid=''; return 0; fi
    sleep .25
  done
  echo 'Cửa sổ chưa thoát sau Command-Q.' >&2
  return 1
}
ready() {
  for try in {1..64}; do
    if ui wait 'Để sau' .5 2>/dev/null; then
      ui enter-app 'Để sau' 2 || ui key-app 53
      if ui wait 'Để sau' .5 2>/dev/null; then ui key-app 53; fi
      sleep .4
    fi
    if ui wait 'Dùng ngay' .5 2>/dev/null; then
      ui enter-app 'Dùng ngay' 2 || ui key-app 36
      if ui wait 'Dùng ngay' .5 2>/dev/null; then ui key-app 53; fi
      sleep .4
    fi
    # Từ 0.3.59, kho trống thì màn chào người mới che danh sách: bấm Bỏ qua như người dùng.
    if ui wait 'Bắt đầu với Vèo' .5 2>/dev/null; then ui enter-app 'Bỏ qua' 2 || true; sleep .4; fi
    if ui wait "$1" 1 2>/dev/null; then return; fi
  done
  ui wait "$1" 1
}
snapshot() {
  sqlite3 -readonly "$db" 'SELECT id,name,head FROM projects ORDER BY id; SELECT project_id,n,label FROM versions ORDER BY project_id,n;'
}
# Lưu trữ là một ngăn (tới 0.3.54) hoặc một nhóm gập mở được trong danh sách (từ 0.3.55): đang mở sẵn thì không bấm nữa.
mo_luu_tru() { ready 'Lưu trữ*'; ui wait 'Thành phẩm' 4 2>/dev/null || ui enter-app 'Lưu trữ*'; }

play() { ui wait 'Thành phẩm' 90; click 'Phát'; ui wait 'Dừng' 6; capture "$1"; click 'Dừng'; }

start_app cu
ready 'Tìm video'
capture '01-mo-vung-lam-viec-0323'
quit_app
VEO_QA_DATA="$data" VEO_QA_CLIP="$fixture" "$runtime/node" "$qa/tao-kho-0323.mjs" "$runtime" "$qa"
old_out="$(find "$data/du-an" -path '*/xuat/*.mp4' -type f)"
[[ -f "$old_out" ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
old_hash="$(hash "$old_out")"
src_hash="$(hash "$fixture")"
cp "$old_out" "$proof/tu-@CU@.mp4"
snapshot > "$proof/lich-su-truoc.txt"
so_ban="$(sqlite3 -readonly "$db" 'SELECT count(*) FROM versions;')"
[[ "$so_ban" -ge 2 ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
sqlite3 -readonly "$db" ".backup \"$scratch/ban-sao/phong-dung.db\""
[[ "$(sqlite3 -readonly "$scratch/ban-sao/phong-dung.db" 'PRAGMA integrity_check;')" == ok ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
ditto "$data/du-an" "$scratch/ban-sao/du-an"

tu_mo_lai='chưa áp dụng'
if [[ "$mode" == thay ]]; then
  # Trước khi phát hành: thay gói ứng dụng tại chỗ, đúng việc trình cập nhật làm trên Mac.
  [[ -z "$(app_pids)" ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
  rm -rf "$installed"
  tar -xzf "$new" -C "$scratch"
else
  # Sau khi phát hành: bản @CU@ tự lấy bản mới từ đường công khai.
  # Chỉ GitHub đi thẳng; máy chủ tài khoản vẫn đâm vào cổng chết nên phiên thử giữ ngoại tuyến.
  sudo networksetup -setproxybypassdomains "$proxy" github.com '*.github.com' '*.githubusercontent.com'
  export NO_PROXY='127.0.0.1,localhost,github.com,githubusercontent.com'
  unset VEO_PHAN_CHAY_GOC
  start_app doi
  ready 'Tìm video'
  for try in {1..60}; do
    if ui wait 'Cập nhật ngay' 1 2>/dev/null; then ui enter-app 'Để sau' 3 || ui key-app 53 || true; fi
    if ui wait 'Dùng ngay' .5 2>/dev/null; then ui enter-app 'Dùng ngay' 2 || true; fi
    if ui wait 'Cập nhật bản @MOI@' 4 2>/dev/null; then break; fi
  done
  ready 'Cập nhật bản @MOI@'
  capture '03-goi-da-duoc-xac-minh'
  old_pid="$app_pid"
  click 'Cập nhật bản @MOI@'
  ui wait 'Cập nhật ngay' 15
  capture '03b-hop-co-gi-moi'
  click 'Cập nhật ngay'
  moc=$SECONDS
  while (( SECONDS - moc < 120 )); do
    if [[ "$(version 2>/dev/null || true)" == '@MOI@' ]] && ! ps -p "$old_pid" >/dev/null 2>&1; then break; fi
    sleep .5
  done
  if ps -p "$old_pid" >/dev/null 2>&1; then
    echo "Sau $((SECONDS - moc)) giây bản @CU@ chưa thoát" >&2
    tu_mo_lai='KHONG: @CU@ chưa thoát'; chup_may chua-thoat; kill "$old_pid" || true
  else
    echo "Bản @CU@ thoát sau $((SECONDS - moc)) giây" >&2
  fi
fi
[[ "$(version)" == '@MOI@' ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
codesign --verify --deep --strict "$installed"
worker="$(hash "$installed/Contents/Resources/worker/dung-app.mjs")"
[[ "$worker" == "${VEO_QA_WORKER_SHA:?}" ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
if [[ "$mode" == thay ]]; then
  start_app moi
else
  moc=$SECONDS; app_pid=''
  while (( SECONDS - moc < 120 )); do
    app_pid="$(app_pids | awk -v old="$old_pid" '$1 != old {print; exit}')"
    if [[ -n "$app_pid" ]]; then break; fi
    sleep .5
  done
  if [[ -n "$app_pid" ]]; then
    echo "Bản @MOI@ tự mở lại sau $((SECONDS - moc)) giây" >&2
    [[ "$tu_mo_lai" == KHONG* ]] || tu_mo_lai="tự mở sau $((SECONDS - moc)) giây"
  else
    # Ghi lại rồi tự mở để vẫn kiểm được dữ liệu và bản mới; bài đỏ ở cuối.
    echo "Bản @MOI@ chưa tự mở lại sau 120 giây" >&2
    [[ "$tu_mo_lai" == KHONG* ]] || tu_mo_lai='KHONG: chưa tự mở lại'
    chup_may khong-tu-mo-lai
    start_app moi
  fi
fi
mo_luu_tru
play '04-phat-ban-cu-trong-@SO_MOI@'
click 'Tài khoản'
click 'Gói & tín dụng'
ui wait 'Theo năm · Giảm 20%' 12
sleep .6
capture 'goi-thang-@SO_MOI@'
click 'Theo năm · Giảm 20%'
sleep .6
capture 'goi-nam-@SO_MOI@'
click 'Theo tháng'
ui key-app 53
sleep .6
[[ "$(hash "$old_out")" == "$old_hash" && "$(hash "$fixture")" == "$src_hash" ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
snapshot > "$proof/lich-su-sau.txt"
cmp "$proof/lich-su-truoc.txt" "$proof/lich-su-sau.txt"
click 'Xuất lại'
ui wait '720p' 12
ui dump x > "$proof/cay-hop-xuat.txt"
test "$(grep -c 'Sắp ra mắt' "$proof/cay-hop-xuat.txt")" -ge 2
for do_net in 2K 4K; do
  ui wait "$do_net*" 5
  if ui click "$do_net*" 2 2>/dev/null; then echo "$do_net chưa khoá" >&2; exit 1; fi
done
capture 'hop-xuat-2k-4k'
click '720p'
ui click-app 'Tên tệp'
ui key-app 0 cmd
printf '%s' 'Xuat lai @SO_MOI@' | pbcopy
ui paste-app 'Tên tệp'
ui key-app 48
click 'Xuất 1 tệp'
ui wait 'Đã xuất xong 1 video' 120
ui wait 'Thành phẩm' 20
new_out="$(find "$data/du-an" -path '*/xuat/*.mp4' -type f ! -path "$old_out")"
[[ -f "$new_out" ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
new_hash="$(hash "$new_out")"
cp "$new_out" "$proof/tu-@SO_MOI@.mp4"
for t in '@CU@' @SO_MOI@; do
  "$runtime/ffprobe" -v error -show_entries stream=codec_name,width,height,avg_frame_rate,nb_frames -of json "$proof/tu-$t.mp4" > "$proof/video-$t.json"
  jq -e '.streams | any(.codec_name=="h264" and .width==720 and .height==1280 and .avg_frame_rate=="30/1" and (.nb_frames|tonumber)>0)' "$proof/video-$t.json" >/dev/null
  jq -e '.streams | any(.codec_name=="aac")' "$proof/video-$t.json" >/dev/null
done
cmp "$proof/video-@CU@.json" "$proof/video-@SO_MOI@.json"
quit_app
start_app mo-lai-@SO_MOI@
ready 'Thành phẩm'
play '05-phat-mp4-@SO_MOI@-sau-khi-mo-lai'
[[ "$(hash "$new_out")" == "$new_hash" && "$(hash "$old_out")" == "$old_hash" ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }

if [[ "$mode" == thay ]]; then
  mau225="$HOME/Documents/QA 225 Clip Moi.mp4"
  "$runtime/ffmpeg" -v error -f lavfi -i testsrc2=size=640x360:rate=30 -f lavfi -i sine=frequency=440:sample_rate=48000 \
    -t 55 -c:v libx264 -preset ultrafast -pix_fmt yuv420p -c:a aac "$mau225"
  click 'Thêm video'
  click 'Chọn clip quay thô'
  sleep 1
  ui wait 'Chọn clip quay thô' 12
  ui key-app 5 shift-cmd
  sleep .6
  printf '%s' "$mau225" | pbcopy
  ui key-app 9 cmd
  sleep .8
  ui key-app 36
  click Open
  ui wait 'Xem QA 225 Clip Moi' 12
  ui wait 'Hệ thống đang dựng bản đầu' 8
  for try in {1..20}; do
    anh225="$(find "$data/du-an" -name 'anh-clip-goc-*.jpg' -type f -size +0c -print -quit)"
    if [[ -n "$anh225" ]]; then break; fi
    sleep .2
  done
  [[ -n "$anh225" ]] || { echo 'Thiếu ảnh từ clip gốc trong lúc dựng' >&2; exit 1; }
  ui wait 'Hệ thống đang dựng bản đầu' 2
  capture '08-anh-thu-nho-trong-luc-dung'
  cp "$anh225" "$proof/08-anh-clip-goc.jpg"
fi
quit_app

# Giữ bản đã nâng ở chỗ riêng, rồi phục hồi đúng đường dẫn kho thử mà bản cũ đã lưu.
mv "$installed" "$scratch/ban-@SO_MOI@.app"
mv "$data/du-an" "$db" "$scratch/kho-@SO_MOI@/"
for ext in shm wal; do if [[ -f "$db-$ext" ]]; then mv "$db-$ext" "$scratch/kho-@SO_MOI@/"; fi; done
ditto "$scratch/ban-sao/du-an" "$data/du-an"
cp "$scratch/ban-sao/phong-dung.db" "$db"
tar -xzf "$old" -C "$scratch"
[[ "$(version)" == '@CU@' && "$(hash "$bin")" == "$old_binary" ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
if [[ "$mode" == that ]]; then
  sudo networksetup -setsecurewebproxystate "$proxy" on
  export HTTPS_PROXY='http://127.0.0.1:59344' VEO_PHAN_CHAY_GOC='http://127.0.0.1:59343/runtime' NO_PROXY='127.0.0.1,localhost'
  sudo networksetup -setproxybypassdomains "$proxy" Empty
fi
start_app quay-lui
ready 'Lưu trữ*'
capture '06-quay-lui-mo-duoc-kho-cu'
[[ "$(hash "$old_out")" == "$old_hash" && "$(hash "$scratch/kho-@SO_MOI@/${new_out#"$data/"}")" == "$new_hash" ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
snapshot > "$proof/lich-su-quay-lui.txt"
cmp "$proof/lich-su-truoc.txt" "$proof/lich-su-quay-lui.txt"
[[ "$(sqlite3 -readonly "$db" 'PRAGMA integrity_check;')" == ok ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
old_play=false
mo_luu_tru
if ui wait 'Thành phẩm' 20; then
  play '07-phat-tu-ban-sao-sau-quay-lui'
  old_play=true
else
  capture '07-kiem-khung-xem-ban-cu'
fi
quit_app
jq -n --arg tuMoLai "$tu_mo_lai" --arg os "$(sw_vers -productVersion)" --arg chip "$arch" --arg mode "$mode" --arg worker "$worker" \
  --arg package "$(hash "$new")" --arg old "$old_hash" --arg new "$new_hash" --argjson versions "$so_ban" --argjson oldPlay "$old_play" \
  '{tuMoLai:$tuMoLai,macOS:$os,chip:$chip,cachCapNhat:$mode,tu:"@CU@",den:"@MOI@",workerSha256:$worker,goiSha256:$package,shaVideoCu:$old,shaVideoMoi:$new,soBanSua:$versions,baoToanKho:true,moLaiPhat:true,quayLuiBangBanSao:true,phatLaiBangBanCu:$oldPlay}' |
  tee "$proof/ket-qua.json"
[[ "$tu_mo_lai" != KHONG* ]] || { echo "Nâng cấp đạt nhưng không tự mở lại: $tu_mo_lai" >&2; exit 1; }
