# Music Pro by AD — iOS (bản 1.0.0)

App nghe nhạc YouTube cho iPhone, dựng lại theo Music Pro bản Android đã ngừng hoạt động.
Cài bằng **TrollStore** (build không ký qua GitHub Actions), máy đích: iPhone 12 Pro / iOS 16.3.1.
Cài xong mở lên nghe luôn — không đăng nhập, không API key, không kích hoạt. Chỉ cần có mạng.

## Cách build

1. Up toàn bộ cây source này lên 1 repo GitHub (giữ nguyên cấu trúc thư mục).
2. Đẩy kèm file workflow vào `.github/workflows/build.yml` (trong gói đã có sẵn;
   khi nhận file rời `build-1.0.0.yml` thì chép nội dung vào đúng đường đó).
   Mỗi lần sửa workflow phải **commit mới** — nút Re-run chỉ chạy lại workflow của commit cũ.
3. Vào tab Actions, chờ job "Build MusicPro (TrollStore IPA)" xanh, tải artifact
   `MusicPro-TrollStore-ipa` về, giải nén được `MusicPro-TrollStore.ipa`.
4. Mở TrollStore trên iPhone, bấm + và chọn file .ipa để cài.

## Có gì trong app

- **3 tab đúng bản gốc:** Playlist / Tìm kiếm / Thêm.
  - *Playlist:* Nghe gần đây, Yêu thích, playlist tự tạo (tạo/xoá/thêm bài), phát tất cả.
  - *Tìm kiếm:* tìm bài trên YouTube Music, chip chủ đề, mục Thịnh hành theo quốc gia,
    thẻ **Nhập playlist YouTube** bằng link (tự tải bài về thành playlist, tối đa ~300 bài).
  - *Thêm:* tắt video mặc định, hẹn giờ tắt nhạc (5–60 phút), quốc gia thịnh hành,
    màu trình phát (5 màu), xoá lịch sử nghe, thông tin phiên bản.
- **Trình phát mở to:** đĩa ảnh bìa **xoay khi đang phát** (12 giây/vòng, dừng khi tạm dừng),
  thanh tua, trộn bài, lặp lại (tắt / tất cả / 1 bài), yêu thích, thêm vào playlist,
  bật/tắt video ngay trong lúc phát, hẹn giờ, chia sẻ link YouTube.
- **Phát nền:** khoá màn hình / tắt màn hình vẫn nghe tiếp; điều khiển ở màn hình khoá
  và Control Center (play/pause/bài trước/bài sau/tua) kèm ảnh bìa + tên bài.
- Mặc định **chỉ tải tiếng** cho nhẹ máy; bật video trong trình phát khi muốn xem hình.

## Cách app lấy nhạc

Dùng Innertube (API nội bộ của YouTube/YouTube Music, chính là cách các app như
Musi/Demus đang dùng): tìm kiếm + lấy link stream trực tiếp, thử lần lượt 3 client
ANDROID → IOS → WEB.

## Giới hạn đã biết (nói trước)

- YouTube đổi API là link stream có thể hỏng → cần bản cập nhật vá (đúng bệnh của mọi
  app nghe YouTube bên thứ ba).
- Video giới hạn tuổi / chặn khu vực có thể không phát được, app sẽ báo và chuyển bài kế.
- Chế độ video dùng bản ghép hình+tiếng 360p/720p của YouTube nên nặng hơn chế độ chỉ tiếng.
- Phát nền/màn hình khoá cần test trên máy thật mới khẳng định 100% (bản này mới kiểm tra tĩnh).
