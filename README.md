# Music Pro by AD — iOS (bản 1.0.1)

App nghe nhạc YouTube cho iPhone, dựng lại theo Music Pro bản Android đã ngừng hoạt động.
Cài bằng **TrollStore** (build không ký qua GitHub Actions), máy đích: iPhone 12 Pro / iOS 16.3.1.
Cài xong mở lên nghe luôn — không đăng nhập, không API key, không kích hoạt. Chỉ cần có mạng.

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
   khi nhận file rời `build-1.0.1.yml` thì chép nội dung vào đúng đường đó).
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
  bật/tắt video ngay trong lúc phát, hẹn giờ, chia sẻ link YouTube.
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
