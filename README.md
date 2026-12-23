# EventHub

**EventHub 0.2.0** dùng Supabase để đồng bộ sự kiện, đơn và vé mô phỏng giữa Android và web. [Cấu hình và cấp quyền quản trị](docs/supabase.md) · [Dự án EventHub](https://supabase.com/dashboard/project/orjrelpvyicjagopsylf)

Bản đồng bộ cần tệp `.env.supabase.json` đã cấu hình. Trên Android, dữ liệu đã xem có thể dùng khi mất mạng; xem [AI, offline và ký APK](docs/offline-ai-release.md) để biết phạm vi và giới hạn. Để chạy lại bản demo cục bộ với dữ liệu cũ, dùng `flutter run --dart-define=EVENTHUB_LOCAL=true`. Kịch bản trình diễn dưới đây dành cho chế độ cục bộ.

[Kịch bản trình diễn 3 phút 40 giây](docs/demo_script.md) · [Phạm vi và giới hạn](docs/demo_scope.md) · [Kế hoạch DEMO-08](specs/002-demo-delivery/plan.md)

[Polar Sandbox: cấu hình, kiểm thử và hoàn tác](docs/polar-sandbox.md) · [VNPay Sandbox: cấu hình, kiểm thử và giới hạn](docs/vnpay-sandbox.md)

## Bảng quản trị web

Chạy với Flutter 3.47.6 và Dart 3.13.5 từ thư mục gốc. Khi dùng Windows, xem lưu ý về `PUB_CACHE` bên dưới nếu dự án và bộ nhớ đệm nằm trên hai ổ đĩa.

```bash
flutter pub get
flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define-from-file=.env.supabase.json
python -m http.server 8078 --bind 127.0.0.1 --directory build/web
```

Mở [trang quản trị](http://127.0.0.1:8078/#/admin) và đăng nhập bằng tài khoản có quyền `admin`. Người tham dự được chuyển về Khám phá. Khi phát triển, có thể dùng `flutter run -d chrome --web-port 8078 --dart-define-from-file=.env.supabase.json` sau khi dừng máy chủ trên cổng này.

1. Mở **Tổng quan** để xem số vé, doanh thu mô phỏng, tỷ lệ lấp đầy và phân bố vé theo thành phố. Chọn chỉ số trên biểu đồ và trỏ vào từng cột để xem chi tiết.
2. Chọn **Tạo sự kiện** hoặc mở **Sự kiện** để tìm, lọc và chỉnh sửa. Dùng menu **⋯** để xem chi tiết, chuyển về bản nháp, xuất bản hoặc đổi trạng thái nổi bật. Giá và số chỗ được đặt lúc tạo. **Ban tổ chức** cho phép lọc theo đơn vị.
3. Chọn **Mở ứng dụng** để thử vai người tham dự. Đặt vé cho một sự kiện sắp diễn ra rồi bấm biểu tượng bảng điều khiển trên thanh tiêu đề để trở về. Mở **Đơn đặt vé** và chọn đơn vừa tạo.

Số liệu gồm vé bán sẵn của tám sự kiện mẫu và đơn mô phỏng mới từ cả Android lẫn web. Đơn mới có mã đơn và thông tin chi tiết. Bảng quản trị không hiển thị QR riêng của người mua. Nút làm mới tải lại dữ liệu từ Supabase. Trong chế độ cục bộ, bảng quản trị chỉ đọc dữ liệu cùng trình duyệt và cùng địa chỉ máy chủ.

## Cài APK trên Android

Bản đồng bộ có tên **EventHub**, mã gói `com.eventhub.eventhub_app`, phiên bản `0.2.0+3`. Dùng tệp `app-release.apk` được bàn giao hoặc tạo từ mã nguồn theo hướng dẫn bên dưới. Tệp trong thư mục `build/` không được lưu vào Git.

APK hỗ trợ Android 7.0 (API 24) trở lên và chứa mã cho `armeabi-v7a`, `arm64-v8a`, `x86_64`. Đã chạy trên máy ảo Pixel 10a dùng Android 17 (API 37, x86_64). Chưa kiểm tra trên điện thoại thật hoặc iOS.

Trên máy có Android SDK Platform-Tools, kết nối một thiết bị đã bật gỡ lỗi USB hoặc mở một máy ảo, rồi chạy từ thư mục dự án. Nếu nhận riêng tệp APK, thay đường dẫn ở lệnh cài đặt bằng đường dẫn tới tệp đó.

```bash
adb devices
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell am start -n com.eventhub.eventhub_app/.MainActivity
```

Nếu có nhiều thiết bị, thêm `-s <device-id>` sau `adb` trong lệnh cài đặt và khởi chạy. Cờ `-r` giữ dữ liệu khi cập nhật bản cùng chữ ký và mã phiên bản tương thích. Bản release dùng keystore được cấu hình riêng; xem [hướng dẫn ký](docs/offline-ai-release.md). Nếu chữ ký khác, dùng máy ảo khác để tránh mất vé khi gỡ bản cũ.

## Công nghệ

- Flutter / Dart
- Material 3 và localization tiếng Việt
- Riverpod (`flutter_riverpod`)
- Điều hướng (`go_router`)
- Supabase Auth, PostgreSQL, Realtime và `supabase_flutter`

## Yêu cầu môi trường

- Đã kiểm tra với Flutter Stable 3.47.6 và Dart 3.13.5. Kiểm tra `flutter --version` và `dart --version` theo ràng buộc trong `pubspec.yaml`.
- Android SDK, Android Studio và Android emulator hoặc thiết bị Android để chạy Android
- Xcode trên macOS để build/chạy iOS

## Chạy từ mã nguồn

Trên Windows, nếu Kotlin báo `this and base files have different roots`, đặt bộ nhớ đệm Pub cùng ổ đĩa với dự án trước khi chạy các lệnh Flutter. Lệnh PowerShell này tạo đường dẫn bên ngoài thư mục dự án và chỉ áp dụng cho phiên hiện tại.

```powershell
$env:PUB_CACHE = Join-Path (Split-Path -Parent $PWD.Path) '.pub-cache'
```

```bash
flutter pub get
flutter run --dart-define-from-file=.env.supabase.json
```

Chọn thiết bị Android đang kết nối nếu cần:

```bash
flutter devices
flutter run -d <device-id> --dart-define-from-file=.env.supabase.json
```

## Kiểm tra và tạo APK

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter build apk --release --no-pub --dart-define-from-file=.env.supabase.json
```

APK được tạo tại `build/app/outputs/flutter-apk/app-release.apk`. Dùng `apksigner verify --verbose` và `aapt dump badging` trong Android SDK Build-Tools với đường dẫn APK để kiểm tra chữ ký, phiên bản và kiến trúc.

## Cấu trúc chính

```text
lib/
├── app/                 # Cấu hình ứng dụng, router, theme
├── core/theme/          # Token màu sắc, khoảng cách và bo góc
├── core/widgets/        # Component và widget dùng chung
├── features/            # Các tính năng, gồm admin/ cho bảng quản trị web
└── main.dart            # Entry point và ProviderScope
web/                     # Trang khởi động Flutter web
supabase/                # Lược đồ, dữ liệu mẫu và kiểm thử SQL
tool/                    # Công cụ xuất dữ liệu mẫu
test/                    # Kiểm thử nghiệp vụ, kho dữ liệu và giao diện
docs/                    # Phạm vi và kịch bản trình diễn
specs/                   # Đặc tả, kế hoạch và các bước kiểm tra
```

## Chức năng hiện có

- Khám phá và Vé của tôi dành cho tất cả tài khoản. Ban tổ chức dành cho tài khoản có quyền.
- Material 3, light theme Indigo và locale tiếng Việt.
- Component dùng chung: nút, trường nhập, chip danh mục, tiêu đề mục, thẻ sự kiện và trạng thái trống.
- Trong bản debug, trang xem trước design system có thể mở qua đường dẫn `/__debug/design-system`; thanh menu không hiển thị nút mở trang này. Trang xem trước không có trong bản release.
- Có 8 sự kiện mẫu hư cấu, được dùng cho cả hai chế độ.
- Giờ bắt đầu của các sự kiện mẫu cố định từ 12/12/2026 đến 13/03/2027 theo UTC. Danh sách sắp diễn ra chỉ gồm sự kiện chưa bắt đầu. Nếu danh sách trống, tạo và xuất bản sự kiện mới với lịch tương lai.
- Trong chế độ cục bộ, dùng menu vai trò trên thanh tiêu đề để chọn **Ban tổ chức · Demo** hoặc **Người tham dự · Demo**. Ban tổ chức có thể tạo bản nháp, chỉnh sửa, xuất bản và xem thống kê mô phỏng cho sự kiện của mình. Giá và sức chứa được đặt khi tạo.
- Homepage hỗ trợ tìm kiếm (không phân biệt dấu/hoa thường), lọc danh mục, xem sự kiện nổi bật và mở chi tiết.
- Có thể chọn một loại vé, đặt 1–4 vé mô phỏng, xem tổng tiền VND và xác nhận đơn miễn phí hoặc trả phí. Không phát sinh thanh toán thực tế.
- Sự kiện, đơn và vé nằm trong Supabase khi đăng nhập; chế độ cục bộ dùng `shared_preferences`. Ví hiển thị vé mới trước. Mã QR ở chế độ đồng bộ do máy chủ cấp và được lưu cùng vé.
- Máy chủ kiểm tra mã khi check-in trực tuyến và chặn lượt trùng. QR vẫn chỉ dùng cho demo, có thể bị sao chép và không xác thực danh tính.

## Chỉnh sửa dữ liệu sự kiện demo

- Dữ liệu mẫu nằm trong `lib/features/discovery/data/mock/sample_events.dart`.
- Model sự kiện, loại vé và hợp đồng repository nằm trong `lib/features/discovery/domain/`.
- Cập nhật sự kiện hoặc giá vé bằng các giá trị VND nguyên; thời gian seed dùng `DateTime.utc` để kết quả ổn định giữa máy và bài kiểm thử.
- `bannerAssetPath` để `null` khi chưa có ảnh được cấp phép. Widget ảnh hiển thị hình minh họa dự phòng cục bộ; repository không tải dữ liệu qua mạng.
- Repository mẫu được cung cấp qua `eventRepositoryProvider` tại `lib/features/discovery/presentation/providers/event_providers.dart`.
- Banner cục bộ và nguồn tạo ảnh được ghi trong [`assets/images/events/README.md`](assets/images/events/README.md). Muốn đổi ảnh, thay file cùng tên hoặc cập nhật đường dẫn `bannerAssetPath` và danh sách assets trong `pubspec.yaml`.

## Thử luồng đặt vé

1. Mở một sự kiện trong tab **Khám phá** và chọn loại vé.
2. Chọn số lượng từ 1 đến 4, xem tổng tiền rồi nhấn **Xác nhận đặt vé**.
3. Xem xác nhận, mở **Vé của tôi** và chạm từng vé để xem QR.
4. Đăng nhập cùng tài khoản trên thiết bị khác để kiểm tra ví. Trong chế độ cục bộ, kiểm tra bằng cách mở lại ứng dụng trên cùng máy.

Để chạy lại, dùng tên sự kiện mới và so sánh số liệu trước và sau khi đặt vé. Nếu chủ động chọn **Cài đặt Android → Ứng dụng → EventHub → Bộ nhớ → Xóa dữ liệu**, tất cả sự kiện tự tạo, đơn và vé cục bộ sẽ mất.

## Check-in mô phỏng trực tuyến

- Đăng nhập bằng tài khoản admin hoặc ban tổ chức có quyền đối với sự kiện. Trên web, chọn **Check-in** trong bảng quản trị; trên Android, mở **Ban tổ chức → Check-in**.
- Chọn sự kiện đã xuất bản, mở camera và quét QR vé. Có thể nhập mã QR khi camera không khả dụng. Máy chủ xác nhận vé thuộc sự kiện và chỉ ghi nhận lượt check-in đầu tiên; quét lại hiện thông báo đã check-in.
- Số lượt xuất hiện trên màn hình check-in và bảng tổng quan admin; ví hiển thị trạng thái check-in của vé. Cần kết nối Supabase và cho phép camera; web cần HTTPS hoặc localhost. Chế độ cục bộ không có check-in.
- Đây là check-in cho vé mô phỏng, không có thanh toán thật. QR là mã mang quyền sử dụng có thể bị sao chép; không dùng tính năng này để kiểm soát ra vào sự kiện thật nếu chưa hoàn thiện bảo mật và kiểm thử vận hành.

## Chưa triển khai

Chưa có thanh toán thật hoặc quy trình kiểm soát vào cửa cho sự kiện thật. Gemini hỗ trợ gợi ý sự kiện khi dịch vụ được cấu hình. Lộ trình demo nằm trong [`docs/demo_scope.md`](docs/demo_scope.md).

Quản lý dừng bán, ẩn và khôi phục sự kiện cùng hồ sơ cá nhân: xem [hướng dẫn](docs/event-lifecycle.md).
