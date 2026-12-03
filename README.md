# Music Pro by AD — iOS (bản 1.0.5)

App nghe nhạc YouTube cho iPhone, dựng lại theo Music Pro bản Android đã ngừng hoạt động.
Cài bằng **TrollStore** (build không ký qua GitHub Actions), máy đích: iPhone 12 Pro / iOS 16.3.1.
Cài xong mở lên nghe luôn — không đăng nhập, không API key, không kích hoạt. Chỉ cần có mạng.

## Có gì mới ở 1.0.5 (theo bằng chứng log test máy thật của bản 1.0.3/1.0.4)

Log 1.0.4 đã kết luận dứt điểm mấy chuyện: nhịp nền cho thấy **app còn sống,
phiên âm thanh vẫn đúng loại Playback, mà player bị hệ thống dừng sau ~1 giây
ở nền** — và log 1.0.3 chôn ở cuối file còn cho thấy item tiếng tách chết vì
**HTTP 403 Forbidden** (CoreMediaErrorDomain -12660), không phải chuyện định
dạng. Bản 1.0.5 xử lý theo đúng chuỗi bằng chứng đó:

- **Chế độ nhạc quay lại dùng tiếng tách (file tiếng thuần), có bảo hiểm 2 lớp:**
  mọi lần test trước đây bài đang phát luôn là file gộp (có rãnh hình) nên ra
  nền là bị hệ thống dừng theo luật file-có-hình. Nay chế độ nhạc ưu tiên
  **tiếng tách AAC** — file tiếng thuần, phát nền áp dụng luật của nhạc.
  Lớp bảo hiểm 1: AVPlayer xin file kèm **danh tính của đúng client Android
  đã xin link** (User-Agent Android gắn vào asset) để qua cửa 403.
  Lớp bảo hiểm 2: nếu item tiếng tách vẫn chết, bộ phát **tự lùi về bản gộp**
  cho chính bài đó (giữ nguyên vị trí phát, tối đa 1 lần mỗi lần tải, log:
  `PLAYER item lỗi (tiếng-tách) → tự lùi về bản gộp`) — không bao giờ mất
  tiếng ở foreground như các vòng trước.
- **App tự kiểm tra bản cài lúc mở:** ngay sau dòng mở phiên, log ghi
  `KIỂM TRA BẢN CÀI: UIBackgroundModes=...` đọc từ chính bản đang chạy —
  bản build mà thiếu khai báo phát nền là lộ ra ngay trong log, khỏi đoán.
- **Đầu dò video:** khi phát bài có hình, mỗi 2 giây ghi 1 dòng
  `đầu dò video:` (thời gian phát, rate, status, cỡ hình) và khung video
  ghi thêm `khung video: readyForDisplay=...` mỗi lần thay đổi — phân định
  rạch ròi "player chạy mà hình đứng" (stream là ảnh tĩnh) với "player
  không sẵn sàng hiện hình" (lỗi phía app).
- **Hộp đen tiến trình:** log 1.0.4 còn cho thấy app **tự chết ở nền** ít
  nhất 2 lần (phiên mới mở ngay sau khi ra nền vài giây, không phải anh tự
  tắt mở). Nay app ghi đè file dấu vết `MusicPro-alive.txt` mỗi 5 giây
  (giờ + trạng thái app + trạng thái phát); lần mở app sau sẽ ghi vào log
  dòng `HỘP ĐEN: phiên trước còn sống tới ...` để biết phiên trước chết
  ở nhịp nào.

## Có gì mới ở 1.0.4 (theo bằng chứng log test máy thật của bản 1.0.3)

Bản 1.0.3 đã phát nhạc ngon ở chế độ tiếng (bản gộp itag 18, không còn lỗi tải
item), nhưng lớp video tự dựng (backing layer) vẫn **không lên hình** trên máy
thật dù item phát thật và mọi thông số layer đều đúng; cơ chế tháo/gắn layer
khi ra nền còn bắn lạc (log thấy tháo mà không gắn lại). Bản 1.0.4 thay tận gốc:

- **Video dùng khung chính chủ của Apple:** bỏ hẳn lớp `AVPlayerLayer` tự dựng,
  chuyển sang **AVPlayerViewController** — khung mà mọi app xem video dùng. Nó
  tự quản lý layer hiển thị và PiP: ở chế độ video có sẵn bộ điều khiển gốc
  (tua, toàn màn hình, AirPlay, **nút PiP**) và tự thu nhỏ khi vuốt về Home.
  Các mốc PiP (bắt đầu/dừng/lỗi) đều ghi log qua delegate.
- **Chế độ nhạc tắt hẳn rãnh hình trong item:** file gộp vẫn chứa rãnh hình dù
  chỉ nghe tiếng — khi item sẵn sàng phát ở chế độ nhạc, bộ phát **tắt các rãnh
  hình** để player đối xử item như tiếng thuần, luật phát nền áp dụng sạch
  (log: `PLAYER chế độ nhạc: đã tắt <n> rãnh hình trong item`).
- **Log nhịp nền chẩn đoán phát nền:** phát nền vẫn bị dừng sau vài giây ở nền
  ở bản trước mà chưa rõ do app bị treo tiến trính hay hệ thống tự dừng player.
  Nay mỗi lần vào nền với công tắc BẬT, app ghi 1 dòng mở đầu (category của
  phiên âm thanh + thời gian nền còn lại) rồi **mỗi giây 1 dòng nhịp** (status
  của player + rate + session), tối đa 20 nhịp, có xin background task đàng
  hoàng. Nhịp đứt đoạn = app bị treo; nhịp còn mà status về paused = hệ thống
  dừng player — vòng test này kết luận dứt điểm.

## Có gì mới ở 1.0.3 (theo bằng chứng log test máy thật của bản 1.0.2)

Bản 1.0.2 đã chọn đúng tiếng AAC (itag 140) nhưng trên máy thật **cả Opus lẫn AAC
dạng tách riêng (adaptive) đều chết ở bước tải AVPlayerItem — 5/5 lần**. Qua 3 phiên
test, định dạng duy nhất từng phát thật được là **bản gộp (muxed progressive,
itag 18/22)**. Bản 1.0.3 đổi theo bằng chứng đó:

- **Chế độ nhạc dùng luôn bản gộp:** có bản gộp (itag 22 → 18) có link là dùng làm
  nguồn phát bất kể chế độ; chế độ chỉ nghe tiếng vẫn phát file gộp nhưng giao diện
  giữ ở chế độ đĩa/tiếng. Chỉ khi không có bản gộp mới rơi xuống tiếng tách riêng
  (ưu tiên AAC) làm dự phòng cuối. Dòng log `STREAM OK` ghi rõ `loại=gộp` hay
  `loại=tiếng-tách` kèm itag.
- **Lớp video đổi sang backing layer:** `VideoLayerView` nay dùng view mà chính
  layer của nó là `AVPlayerLayer` (`layerClass`), PlayerView đăng ký layer thật
  vào bộ phát (`registerVideoLayer`) và PiP tạo từ đúng layer đang hiện. Khi item
  video sẵn sàng, log ghi 1 dòng chẩn đoán `VIDEO sẵn sàng:` (số rãnh hình, cỡ
  hình, frame của layer, có superlayer hay không).
- **Phát nền: tháo lớp video khi ra nền:** đã bật phát nền mà item có hình thì khi
  app vào nền, bộ phát **tháo player khỏi lớp video** để phát tiếng tiếp (bản 1.0.2
  bị hệ thống dừng sau vài giây ở nền), vào lại app thì gắn lại. PiP đang chạy thì
  không tháo. Mọi bước đều có log.
- **Log lỗi item in đủ mã:** dòng `PLAYER item lỗi tải` nay kèm domain + code +
  lỗi underlying (bản 1.0.2 chỉ in "unknown error" nên không kết luận được).
- **Sửa tìm kiếm gọi đôi:** một thao tác có thể kích hoạt 2 điểm gọi tìm kiếm liên
  tiếp (log 1.0.2 thấy `SEARCH` cùng một từ khoá 2 lần cách nhau 1 giây) — nay có
  guard: cùng từ khoá trong vòng 1,5 giây thì bỏ qua lần gọi trùng.

## Có gì mới ở 1.0.2 (vá 4 lỗi từ test máy thật của bản 1.0.1)

Bản 1.0.1 phát được (đường ANDROID 17/17 OK) nhưng còn 4 lỗi trên máy thật:

- **Lỗi 1 — chế độ chỉ tiếng im lặng:** bản cũ chọn bản tiếng bitrate cao nhất nên
  trúng **Opus/WebM** — AVPlayer của iOS không giải mã được. Nay **ép tiếng AAC
  (mp4a)** ở cả 3 họ đường (Innertube, Piped, Invidious); log ghi rõ mime + itag
  của định dạng đã chọn trong dòng `STREAM OK`.
- **Lỗi 2 — video chỉ hiện ảnh bìa:** bỏ khung `VideoPlayer` của SwiftUI (nó tự
  dừng khi app ra nền), thay bằng **lớp video AVPlayerLayer** dùng chung
  (`VideoLayerView.swift`) gắn thẳng vào bộ phát.
- **Lỗi 3 — thiếu PiP:** thêm **Picture in Picture** — nút PiP ở góc khung video,
  và tự thu nhỏ khi thoát app lúc video đang chạy (iOS 14.2+).
- **Lỗi 4 — đã bật phát nền vẫn dừng khi tắt màn hình/thoát app:** gia cố tầng
  phát nền (mỗi lần phát đều khẳng định lại `AVAudioSession` playback + active)
  và **ghi log bằng chứng**: mọi sự kiện vào nền/vào lại/gián đoạn âm thanh đều
  vào `MusicPro.log` kèm trạng thái công tắc; item nào tải lỗi cũng ghi log
  `PLAYER item lỗi tải` thay vì chết lặng như trước.
- **Đưa đường ANDROID lên đầu hàng:** thứ tự mới ANDROID → IOS → WEB_REMIX →
  ANDROID_VR → TV nhúng → WEB nhúng → Piped → Invidious. Ba đường đã chết ở
  1.0.1 (VR/TV/WEB nhúng) chỉ còn làm dự phòng cuối, bấm bài là phát gần như ngay.

## Có gì mới ở 1.0.1 (theo kết quả test máy thật của bản 1.0.0)

- **Lấy link phát làm lại toàn bộ:** bản 1.0.0 dùng 3 client Innertube đời cũ và bị
  YouTube chặn ở mọi bài. Bản này thử lần lượt **10 đường**: ANDROID_VR → TV nhúng →
  WEB nhúng → ANDROID bản mới → IOS bản mới → WEB_REMIX → 4 máy chủ Piped → 3 máy chủ
  Invidious. Đường nào chạy trước thì dùng đường đó.
- **File log lỗi `MusicPro.log`** (trong Documents của app): ghi từng lần lấy link —
  đường nào chạy, đường nào bị chặn, lý do YouTube trả về. Xem/gửi/xoá ở
  **tab Thêm > Nhật ký**. App có lỗi thì gửi file này là khoanh được nguyên nhân ngay.
- **Tìm kiếm có gợi ý** hiện ngay trong lúc gõ.
- **Tab Khám phá mới:** Thịnh hành / Nhạc mới / Nhạc hot (theo quốc gia ở tab Thêm).
- **Thanh phát mini vuốt xuống để ẩn** (nhạc vẫn phát, hiện lại bằng nút nốt nhạc nổi),
  vuốt lên để mở trình phát to, có thêm **nút X tắt hẳn**. Trình phát to vuốt xuống
  ở vùng thanh trên để thu về mini.
- **Phát nền thành công tắc thật, mặc định TẮT** (tab Thêm): tắt thì khoá màn hình là
  dừng nhạc; muốn nghe khi tắt màn hình thì bật công tắc này lên.

## Cách build

1. Up toàn bộ cây source này lên 1 repo GitHub (giữ nguyên cấu trúc thư mục).
2. Đẩy kèm file workflow vào `.github/workflows/build.yml` (trong gói đã có sẵn;
   khi nhận file rời `build-1.0.5.yml` thì chép nội dung vào đúng đường đó).
   Mỗi lần sửa workflow phải **commit mới** — nút Re-run chỉ chạy lại workflow của commit cũ.
3. Vào tab Actions, chờ job "Build MusicPro (TrollStore IPA)" xanh, tải artifact
   `MusicPro-TrollStore-ipa` về, giải nén được `MusicPro-TrollStore.ipa`.
4. Mở TrollStore trên iPhone, bấm + và chọn file .ipa để cài.

## Có gì trong app

- **4 tab:** Playlist / Khám phá / Tìm kiếm / Thêm.
  - *Playlist:* Nghe gần đây, Yêu thích, playlist tự tạo (tạo/xoá/thêm bài), phát tất cả.
  - *Khám phá:* Thịnh hành (có xếp hạng) / Nhạc mới / Nhạc hot theo quốc gia.
  - *Tìm kiếm:* tìm bài trên YouTube Music kèm gợi ý khi gõ, chip chủ đề,
    thẻ **Nhập playlist YouTube** bằng link (tự tải bài về thành playlist, tối đa ~300 bài).
  - *Thêm:* tắt video mặc định, công tắc phát nền (mặc định tắt), hẹn giờ tắt nhạc (5–60 phút),
    quốc gia thịnh hành, màu trình phát (5 màu), xoá lịch sử nghe, mục Nhật ký lỗi, phiên bản.
- **Trình phát mở to:** đĩa ảnh bìa **xoay khi đang phát** (12 giây/vòng, dừng khi tạm dừng),
  thanh tua, trộn bài, lặp lại (tắt / tất cả / 1 bài), yêu thích, thêm vào playlist,
  bật/tắt video ngay trong lúc phát, **PiP thu nhỏ video**, hẹn giờ, chia sẻ link YouTube.
- **Phát nền:** khoá màn hình / tắt màn hình vẫn nghe tiếp; điều khiển ở màn hình khoá
  và Control Center (play/pause/bài trước/bài sau/tua) kèm ảnh bìa + tên bài.
- Mặc định **chỉ tải tiếng** cho nhẹ máy; bật video trong trình phát khi muốn xem hình.

## Cách app lấy nhạc

Dùng Innertube (API nội bộ của YouTube/YouTube Music, chính là cách các app như
Musi/Demus đang dùng) + Piped + Invidious làm đường dự phòng: tìm kiếm + lấy link
stream trực tiếp, thử lần lượt tới 10 đường cho tới khi có đường chạy.

## Giới hạn đã biết (nói trước)

- YouTube đổi API là link stream có thể hỏng → cần bản cập nhật vá (đúng bệnh của mọi
  app nghe YouTube bên thứ ba).
- Video giới hạn tuổi / chặn khu vực có thể không phát được, app sẽ báo và chuyển bài kế.
- Chế độ video dùng bản ghép hình+tiếng 360p/720p của YouTube nên nặng hơn chế độ chỉ tiếng.
- Phát nền/màn hình khoá cần test trên máy thật mới khẳng định 100% (bản này mới kiểm tra tĩnh).
