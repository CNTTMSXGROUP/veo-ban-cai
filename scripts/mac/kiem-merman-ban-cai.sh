#!/usr/bin/env bash
set -euo pipefail
echo "bash $BASH_VERSION" >&2
qa="${1:?thư mục thử}"
[[ "${GITHUB_ACTIONS:-}" == true && "$qa" == "$RUNNER_TEMP/veo-qa-mac-cap-nhat" && "$(stat -f %Su /dev/console)" == runner ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
proof="$qa/minh-chung"
scratch="$qa/lam"
data="$HOME/Library/Application Support/vn.msxgroup.phongdung"
cache="$HOME/Library/Caches/vn.msxgroup.phongdung/cap-nhat/ban-0.3.43.bin"
arch="$(uname -m)"
runtime_arch="$arch"
if [[ "$arch" == arm64 ]]; then runtime_arch=aarch64; fi
runtime="$data/phan-chay-$runtime_arch"
installed="$scratch/Vèo.app"
bin="$installed/Contents/MacOS/msx-phong-dung"
db="$data/phong-dung.db"
old="${2:?gói 0.3.38}"
new="${3:?gói 0.3.43}"
mode="${4:?thay hoặc that}"
[[ "$mode" == thay || "$mode" == that ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
app_pid='' server_pid='' proxy='' hosts_changed=''
fixture="$HOME/Documents/Veo kho Mac thu.mp4"
mkdir -p "$proof" "$scratch/nhac" "$scratch/ban-sao" "$scratch/kho-0339" "$qa/goi/runtime"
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
[[ "$(version)" == '0.3.43' ]] || { echo "Sai khẳng định ở dòng $LINENO" >&2; exit 1; }
[[ "$(hash "$installed/Contents/Resources/worker/dung-app.mjs")" == "$VEO_QA_WORKER_SHA" ]]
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
    if ui wait 'Dùng ngay' .5 2>/dev/null; then
      ui enter-app 'Dùng ngay' 2 || ui key-app 36
      if ui wait 'Dùng ngay' .5 2>/dev/null; then ui key-app 53; fi
      sleep .4
    fi
    if ui wait "$1" 1 2>/dev/null; then return; fi
  done
  ui wait "$1" 1
}
snapshot() {
  sqlite3 -readonly "$db" 'SELECT id,name,head FROM projects ORDER BY id; SELECT project_id,n,label FROM versions ORDER BY project_id,n;'
}
play() { ui wait 'Thành phẩm' 90; click 'Phát'; ui wait 'Dừng' 6; capture "$1"; click 'Dừng'; }

buoc() { sleep 2; ui dump x > "$proof/cay-$1.txt" 2>/dev/null || true; capture "$1" || true; }
gieo() { VEO_QA_DATA="$data" VEO_QA_CLIP="$fixture" "$runtime/node" "$qa/tao-kho-phu-de.mjs" "$runtime" "$qa" "$@"; }
start_app cu
ready 'Tìm video'
quit_app
gieo
cp "$qa/trang.json" "$proof/trang-truoc.json"
start_app sua
ready 'Tìm video'
buoc 01-mo
click 'Sửa tay'
buoc 02-sua-tay
click 'Lịch sử xuất'
buoc 03-lich-su
xem() {
  click "$1"
  ui wait 'Xem video đã xuất' 12
  sleep .5
  capture "$2-a"
  sleep 3
  capture "$2-b"
  ui dump x > "$proof/cay-$2.txt"
  if grep -q 'Không phát được video' "$proof/cay-$2.txt";then return 1;fi
  ui key-app 53
  sleep .6
  if ui wait 'Xem video đã xuất' 1 2>/dev/null;then return 1;fi
}
xem 'Xem Xuất từ Vèo*' 04-phat
click 'Xuất'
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
printf '%s' 'TEST Merman 0343' | pbcopy
ui paste-app 'Tên tệp'
ui key-app 48
capture '05-xuat'
click 'Xuất 1 tệp'
if ui wait 'Vẫn xuất' 1 2>/dev/null; then click 'Vẫn xuất'; fi
capture '06-dang-xuat'
ui dump x > "$proof/cay-06.txt"
ui wait 'Đã xuất video' 120
buoc 07-da-xuat
xem 'Xem' 08-xem-ngay
new_out="$(find "$data/du-an" -path '*/xuat/*' -name '*TEST*Merman*mp4' -type f -print)"
test -s "$new_out"
cp "$new_out" "$proof/TEST-Merman.mp4"
"$runtime/ffprobe" -v error -show_entries stream=codec_name,width,height,nb_frames -of json "$new_out" > "$proof/mp4.json"
sqlite3 -readonly "$db" "SELECT job_json FROM projects WHERE json_extract(job_json, '$.kind') = 'xuat' ORDER BY json_extract(job_json, '$.endedAt') DESC LIMIT 1;" > "$proof/viec-720.json"
python3 - "$proof/viec-720.json" <<'E'
import json,sys
j=json.load(open(sys.argv[1]))
print('Tron',j['thongSo'].get('demTieng'),j['xuat'].get('res'),j['endedAt']-j['startedAt'])
assert j['state']=='xong' and j['thongSo']['demTieng'] is False
E
click 'Xuất'
ui wait '1080p' 12
click '1080p'
ui click-app 'Tên tệp'
ui key-app 0 cmd
printf '%s' 'TEST Lap 0343' | pbcopy
ui paste-app 'Tên tệp'
ui key-app 48
capture 'lap-05-xuat'
click 'Xuất 1 tệp'
if ui wait 'Vẫn xuất' 1 2>/dev/null; then click 'Vẫn xuất'; fi
capture 'lap-06-dang-xuat'
ui dump x > "$proof/cay-06.txt"
ui wait 'Đã xuất video' 120
buoc lap-07-da-xuat
xem 'Xem' lap-08-xem-ngay
new_out="$(find "$data/du-an" -path '*/xuat/*' -name '*TEST*Lap*mp4' -type f -print)"
test -s "$new_out"
cp "$new_out" "$proof/TEST-Lap.mp4"
"$runtime/ffprobe" -v error -show_entries stream=codec_name,width,height,nb_frames -of json "$new_out" > "$proof/mp4-lap.json"
sqlite3 -readonly "$db" "SELECT job_json FROM projects WHERE json_extract(job_json, '$.kind') = 'xuat' ORDER BY json_extract(job_json, '$.endedAt') DESC LIMIT 1;" > "$proof/viec-1080.json"
python3 - "$proof/viec-1080.json" <<'E'
import json,sys
j=json.load(open(sys.argv[1]))
print('Tron',j['thongSo'].get('demTieng'),j['xuat'].get('res'),j['endedAt']-j['startedAt'])
assert j['state']=='xong' and j['thongSo']['demTieng'] is True
E
python3 - "$proof" <<'E'
import json,sys
for f,w in [('mp4',720),('mp4-lap',1080)]:
 streams=json.load(open(sys.argv[1]+'/'+f+'.json'))['streams']
 assert {s['codec_name'] for s in streams}=={'aac','h264'}
 assert any(s.get('width')==w for s in streams)
E
quit_app
start_app mo-lai
ready 'Tìm video'
if ! ui wait 'Lịch sử xuất' 3;then click 'Sửa tay';fi
sleep 1
click 'Lịch sử xuất'
buoc 09-mo-lai
nut="$(sed -n 's/^AXButton .*\(Xem [^|]*TEST Merman 0343.mp4\) |.*/\1/p' "$proof/cay-09-mo-lai.txt" | head -1)"
test -n "$nut"
xem "$nut" 10-phat-lai
quit_app
