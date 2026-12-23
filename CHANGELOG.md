# Nhật ký thay đổi — EventHub

Ghi kết quả theo từng task, mới nhất ở trên. Chỉ đánh dấu hoàn thành khi có kết quả kiểm thử; nêu rõ phần chưa thực hiện và các giới hạn còn lại.

## [EVENT-LIFECYCLE-PROFILE] - 2026-12-24

**Trạng thái:** Đã triển khai migration và kiểm thử trên sự kiện QA.

### Hoàn thành

- Admin có thể dừng bán, ẩn, khôi phục và mở bán lại sau khi xác nhận; vẫn lưu vé, đơn hàng và số liệu. Sự kiện kết thúc được thể hiện theo thời gian.
- Bổ sung hồ sơ cá nhân; sửa phạm vi provider để phiên đăng nhập sử dụng dữ liệu Supabase thay vì dữ liệu mẫu.
- Xây dựng web release và APK release đã ký; ghi video web, Android, QR dùng camera ảo và thanh toán Polar Sandbox.

### Kiểm thử và giới hạn

- Migration kiểm thử trên PostgreSQL riêng và Supabase bằng giao dịch tự hoàn tác; thao tác trạng thái thực hiện trên sự kiện QA và đã khôi phục. Giữ nguyên cơ chế eh_sync toàn cục.
- Flutter analyze đạt; 16 kiểm thử chọn lọc và kiểm thử gateway hồ sơ đạt. Lần chạy đầy đủ trước các sửa đổi cuối đạt 116 kiểm thử.
- Android kiểm thử trên máy ảo bằng bản debug cài song song; chưa kiểm thử camera vật lý. Lưu hồ sơ được kiểm thử bằng gateway giả lập, chưa kiểm tra lưu trực tiếp trên Supabase.
- Thanh toán Polar Sandbox thành công với hai vé QA. Theo yêu cầu, tạm dừng kiểm thử và xử lý VNPay; trạng thái cuối đã quan sát là đang chờ xác nhận.
## [VNPAY-PENDING] - 2026-12-23

**Trạng thái:** Đã xử lý giới hạn giao dịch chờ; giao dịch Sandbox thật còn bị VNPay chặn.

### Hoàn thành

- Thêm màn hình xem và xác nhận hủy giao dịch VNPay đang chờ; người dùng chỉ hủy được giao dịch của mình. Cập nhật giao diện web và RPC Supabase.
- Giải phóng ba giao dịch QA do nhóm kiểm thử tạo trước đó; không hủy giao dịch khác của người dùng.

### Kiểm thử

- 99 kiểm thử Flutter đạt; kiểm tra RPC hủy, quyền, hủy lặp và IPN đến muộn trên PostgreSQL cục bộ và Supabase trong giao dịch tự hoàn tác.
- Kiểm tra màn hình trên web và hủy đúng một giao dịch QA bằng tài khoản thật; web release và Android debug build thành công.

### Giới hạn và ghi chú

- Mã terminal trong yêu cầu mới khớp cấu hình người dùng cung cấp nhưng VNPay vẫn trả mã 71, tra cứu `S1DYqCu9xM`. Chưa kiểm tra được thanh toán thành công và IPN thật.
- Máy ảo không phản hồi khi cài lại bản Android; chưa xác nhận thay đổi giao diện trên Android. Giao dịch đã được VNPay xử lý không nên hủy để tránh cần đối soát.

## [VNPAY-SANDBOX] - 2026-12-23

**Trạng thái:** Chưa hoàn tất kiểm thử đầu cuối do VNPay trả thông báo website chưa được phê duyệt.

### Hoàn thành

- Thêm lựa chọn VNPay Sandbox và màn hình theo dõi kết quả trên Flutter; giữ lại luồng đặt vé mô phỏng riêng.
- Triển khai bảng giao dịch, RPC giữ chỗ và xác nhận, lịch giải phóng chỗ hết hạn, cùng ba Edge Function Sandbox trên Supabase.

### Kiểm thử

- 98 kiểm thử Flutter và 6 bài Node đạt; phân tích mã không báo lỗi. Kiểm tra SQL cục bộ và Supabase với giao dịch tự hoàn tác đạt; thử hai yêu cầu cùng tranh một chỗ đạt.
- Web và Android máy ảo tạo được giao dịch chờ. Đã xác nhận IPN sai chữ ký bị từ chối và cron giải phóng một giữ chỗ QA.

### Giới hạn và ghi chú

- VNPay trả `Website này chưa được phê duyệt`; chưa kiểm tra được giao dịch thành công và IPN thật. Xem `docs/vnpay-sandbox.md` để liên hệ VNPay và cấu hình.
- Chỉ dùng Sandbox; thanh toán thật, hoàn tiền, đối soát tự động và bắt buộc thanh toán chưa được triển khai.

## [AI-OFFLINE-RELEASE] - 2026-12-22

- Thêm gợi ý Gemini phía Supabase có giới hạn lượt dùng; thêm cache Android theo tài khoản và hàng đợi sửa bản nháp với kiểm tra xung đột phiên bản.
- Thêm cấu hình ký APK release bằng keystore riêng và hướng dẫn sao lưu; không đưa khóa vào Git.
- Đã thử Gemini thực tế, cache và sửa rồi đồng bộ bản nháp QA offline trên máy ảo, bài thử SQL xung đột, 93 bài Flutter (coverage 81,22% trên các tệp được ghi nhận), phân tích mã và benchmark profile trên máy ảo. Chi tiết và giới hạn tại `docs/offline-ai-release.md`.
- Chưa xác nhận quy trình sửa bản nháp offline đầu cuối trên thiết bị thật; web và iOS chưa có cache offline. Thanh toán và vé vẫn mô phỏng. Migration tối ưu đồng bộ theo từng sự kiện trước đây chưa được áp dụng.

## [DEMO-VIDEO] - 2026-12-22

**Trạng thái:** Hoàn thành bản quay demo có phụ đề; còn giới hạn bên dưới.

### Hoàn thành

- Ghi hình trực tiếp web và máy ảo Android: biểu mẫu đăng ký, khám phá, đặt vé mô phỏng, ví, QR, check-in thủ công và các màn hình quản trị.
- Quay tạo, chỉnh sửa, chuyển nháp và xuất bản sự kiện `QA Video Demo 20261222`; xuất video tổng hợp MP4 và phụ đề tiếng Việt trên máy cục bộ.
- Tạo một đơn vé miễn phí mô phỏng cho sự kiện minh họa và check-in vé đó; các dữ liệu demo này vẫn nằm trong Supabase.

### Kiểm thử

- Đối chiếu hình ảnh thực tế: đơn vé thành công, check-in lần đầu, từ chối check-in trùng, sự kiện QA chuyển nháp và xuất bản lại.
- Kiểm tra video MP4 giải mã được; bộ Flutter chạy tuần tự đạt 81 bài trước thay đổi bảo vệ khi đóng màn hình.

### Giới hạn và ghi chú

- Video không có lời thoại. Chưa quay đầy đủ đăng ký thành công, khôi phục mật khẩu hoặc quét QR bằng camera thật. Thanh toán và doanh thu trong sản phẩm là mô phỏng.
- Video nằm ngoài repository; không đưa mã đăng nhập hoặc dữ liệu phiên vào Git. Migration đồng bộ theo sự kiện chưa được áp dụng.

## [UI-HEADER] - 2026-12-22

**Trạng thái:** Hoàn thành phần giao diện thanh menu.

### Hoàn thành

- Dùng chung logo EventHub giữa thanh menu và dashboard quản trị; bố trí lại thao tác quản trị và đăng xuất theo độ rộng màn hình.
- Bỏ nút mở bộ giao diện khỏi menu; trang xem thử vẫn truy cập được qua đường dẫn dành cho phát triển.
- Hoàn thiện thanh điều hướng và nút đăng xuất trên màn hình điện thoại, giữ vùng an toàn và trạng thái mục đang chọn.
- Cho phép ứng dụng dùng lại `eh_sync` khi Supabase chưa có bảng đồng bộ mới; không áp dụng migration.

### Kiểm thử

- Kiểm thử điều hướng, tài khoản và dashboard: 26 bài đạt; kiểm thử logo và menu sau thay đổi cuối: 5 bài đạt.
- Kiểm tra trực quan bản web mô phỏng ở kích thước 1440 × 900 và 390 × 844; dựng APK Android debug thành công.
- Sau chỉnh sửa mobile, các kiểm thử điều hướng, tổ chức và tài khoản chạy thành công; kiểm thử cơ chế nhận biết bảng đồng bộ thiếu và APK debug được dựng lại.
- Cài bản Android kết nối Supabase lên máy ảo Android 16, xem trực tiếp Khám phá, Vé của tôi và Ban tổ chức; tài khoản và dữ liệu hiện có vẫn hiển thị.

### Giới hạn và ghi chú

- Chưa kiểm tra trên điện thoại thật; bản web xem thử sử dụng dữ liệu mô phỏng cục bộ. Chưa kiểm thử đầu cuối sự kiện Realtime sau khi chuyển sang cơ chế dự phòng.

## [FULL-05] - 2026-12-22

**Trạng thái:** Một phần; check-in mô phỏng trực tuyến.

### Hoàn thành

- Thêm màn hình quét QR và nhập mã dự phòng cho admin và ban tổ chức; máy chủ kiểm tra quyền, sự kiện, trạng thái vé và ngăn ghi nhận trùng.
- Hiển thị số vé đã check-in trên dashboard và trạng thái vé trong ví. Áp dụng migration check-in cho dự án Supabase đang dùng.

### Kiểm thử

- Kiểm thử SQL trong giao dịch rollback: quyền admin, ban tổ chức, người tham dự, mã sai, sai sự kiện và check-in lặp.
- Đặt một vé QA trên web và một vé trên Android; quét camera giả lập web thành công, quét lại bị chặn; nhập mã vé thứ hai trên Android thành công; dashboard và ví hiển thị hai lượt.
- `flutter analyze --no-pub` không báo lỗi; bộ Flutter đạt 80/80 sau thay đổi cuối cùng. Android debug build và camera preview trên máy ảo thành công.

### Giới hạn và ghi chú

- Chưa kiểm thử quét bằng camera thật trên điện thoại, iOS hoặc thử tải đồng thời. QR là mã demo có thể bị sao chép, không phải xác thực danh tính hoặc thanh toán. Không đánh dấu FULL-05 hoàn thành cho môi trường thực tế.

## [SYNC-01] - 2026-12-14

**Trạng thái:** Hoàn thành.

### Hoàn thành

- Tạo dự án EventHub trên gói miễn phí của Supabase tại khu vực châu Á – Thái Bình Dương. Áp dụng lược đồ và dữ liệu mẫu bằng SQL Editor. Kiểm tra có 8 sự kiện, 15 loại vé và chưa có tài khoản nhân sự nào.
- Kết nối ứng dụng Android và trang quản trị web phiên bản `0.2.0+3` với cùng dự án. Bổ sung đăng ký, đăng nhập, đăng xuất, phân quyền theo tài khoản và tách dữ liệu từng phiên. Chế độ cục bộ dùng riêng cờ `EVENTHUB_LOCAL=true`.
- Đọc dữ liệu theo chính sách bảo mật cấp hàng. Máy chủ kiểm tra quyền cập nhật sự kiện, giá, giới hạn số vé, sức chứa và mã yêu cầu trước khi ghi đơn cùng các vé trong một giao dịch. Realtime báo thay đổi để ứng dụng đọc lại dữ liệu, kèm kiểm tra khi mở lại và sau mỗi 30 giây.
- Bổ sung hướng dẫn cấu hình, cấp quyền và kiểm tra giữa hai thiết bị trong `docs/supabase.md`. Tệp cấu hình cục bộ nằm ngoài Git.

### Kiểm thử

- `flutter pub get` thành công. `dart format --output=none --set-exit-if-changed lib test tool` kiểm tra 67 tệp, không có thay đổi. `flutter analyze --no-pub` không phát hiện vấn đề. `flutter test --no-pub --reporter expanded --concurrency=3` đạt 76/76 sau khi sửa thiết lập giả lập HTTP và biểu mẫu đăng nhập trong bài kiểm thử.
- Chạy `supabase/tests/eventhub_sync.sql` trên dự án thật với danh tính tạm. Kiểm tra quyền đối với bản nháp, xuất bản, sai giá, giới hạn số lượng, đặt lặp, hết chỗ, quyền đọc đơn và QR, số liệu 2 vé tổng cộng 240.000 ₫ và thay đổi mã đồng bộ. Sau khi hoàn tác còn 8 sự kiện, 0 nhân sự và 0 đơn. API trả HTTP 401 khi đọc sự kiện mà chưa đăng nhập.
- Tạo bản web phát hành và kiểm tra đủ 43 tệp trong `build/eventhub-supabase-web.zip`. Mở trang quản trị khi chưa đăng nhập và kiểm tra thông báo từ chối thông tin đăng nhập sai trên trình duyệt.
- Tiến trình Gradle dừng trong lần dựng APK đầu. Dựng lại thành công với 2 luồng công việc và giới hạn bộ nhớ Java 2.304 MiB. Kiểm tra chữ ký v2, quyền Internet, mã phiên bản 3 và cấu hình Supabase trên cả ba kiến trúc Android. Dùng `adb install -r` trên Pixel 10a chạy Android 17, xác nhận ứng dụng mở màn hình đăng nhập tiếng Việt.

### Giới hạn và lưu ý

- Chủ dự án sẽ cấp quyền quản trị sau. Chưa thử phiên đăng nhập thành công và cập nhật trực tiếp giữa hai thiết bị bằng tài khoản thật. Dịch vụ thư mặc định của Supabase giới hạn người nhận trong nhóm dự án.
- Không chuyển dữ liệu riêng cũ từ trình duyệt hoặc điện thoại lên máy chủ. Thanh toán và QR vẫn là mô phỏng. Bản web chạy trên máy cục bộ, APK dùng chữ ký gỡ lỗi. Chưa kiểm tra máy thật và iOS.
- Công cụ dựng cảnh báo về phông CupertinoIcons và quyền truy cập thư viện gốc của Java. Các bản dựng đều hoàn tất.

## [ADMIN-01] - 2026-12-14

**Trạng thái:** Hoàn thành.

### Hoàn thành

- Bổ sung bảng quản trị Flutter web bằng tiếng Việt tại `/#/admin`. Thanh điều hướng bên trái chuyển thành trình đơn trên màn hình hẹp. Bản Android vẫn mở trang Khám phá.
- Tổng hợp số sự kiện, vé đã bán, doanh thu mô phỏng và tỷ lệ lấp đầy. Biểu đồ cho phép chuyển giữa số vé và doanh thu theo sự kiện, đồng thời thể hiện phân bố vé theo thành phố.
- Hỗ trợ tìm kiếm, lọc theo trạng thái hoặc ban tổ chức, tạo và sửa sự kiện, xuất bản, chuyển về nháp và thay đổi danh sách nổi bật. Biểu mẫu dùng chung đưa người dùng về trường nhập sai khi lưu.
- Kết nối danh sách đơn với kho đặt vé của ứng dụng web. Bổ sung đường dẫn qua lại giữa bảng quản trị và giao diện người tham dự. Cập nhật hướng dẫn chạy trong `README.md`.

### Kiểm thử

- `dart format --output=none --set-exit-if-changed lib test` đạt trên 59 tệp. `flutter analyze --no-pub` không phát hiện vấn đề. `flutter test --no-pub --reporter expanded` đạt 68/68, gồm tám bài kiểm thử quản trị.
- `flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run` thành công. Đã kiểm tra nội dung và tính toàn vẹn của 43 tệp trong `build/eventhub-admin-web.zip`.
- Trên Chromium, kiểm tra bố cục máy tính và điện thoại, tạo bản nháp “Web Demo Lab”, xuất bản, tìm sự kiện trong ứng dụng web và đặt hai vé giá 120.000 ₫ mỗi vé. Khi trở về trang quản trị, số vé tăng từ 549 lên 551 và doanh thu mô phỏng tăng từ 84.580.000 ₫ lên 84.820.000 ₫. Tải lại trang đơn đặt vé vẫn thấy đơn 240.000 ₫.
- `flutter build apk --debug --target-platform android-x64 --no-pub` thành công. Kiểm tra trên máy ảo Android 17 cho thấy giao diện Khám phá, biểu mẫu tạo sự kiện và nút lưu bản nháp vẫn hoạt động. Cài lại bản DEMO-08 bằng `adb install -r` và xác nhận mở được ứng dụng.

### Giới hạn và lưu ý

- Dữ liệu mô phỏng gắn với hồ sơ trình duyệt, giao thức, địa chỉ và cổng. Không đồng bộ với Android. Số vé bán sẵn được tính vào thống kê nhưng không tạo đơn giả trong danh sách đơn đặt vé.
- Chưa có tài khoản quản trị hoặc phân quyền trên máy chủ. Chỉ chạy thử cục bộ, chưa triển khai công khai. Chưa thử Safari, Firefox hoặc iOS.
- Flutter cảnh báo thiếu phông CupertinoIcons khi đóng gói. Giao diện dùng Material Icons. Gradle cảnh báo quyền truy cập thư viện gốc của Java.

## [DEMO-08] - 2026-12-14

**Trạng thái:** Hoàn thành.

### Hoàn thành

- Lập kế hoạch bàn giao trong `specs/002-demo-delivery/`. Đặt tên ứng dụng Android là EventHub, phiên bản `0.1.0+2` và giữ mã gói `com.eventhub.eventhub_app`.
- Tạo bản APK dùng trên lớp, cập nhật hướng dẫn trong `README.md`, phạm vi trong `docs/demo_scope.md` và kịch bản tiếng Việt dài 3 phút 40 giây trong `docs/demo_script.md`.
- Qua rà soát mã, sửa lỗi xuất bản bản nháp đã quá giờ khiến sự kiện biến mất khỏi danh sách sắp diễn ra. Khi xuất bản hoặc đổi lịch sự kiện đã công bố, giờ bắt đầu phải ở tương lai. Nếu giờ kết thúc không sau giờ bắt đầu, biểu mẫu hiện cảnh báo và vô hiệu hóa nút lưu để tránh báo nhầm lỗi bộ nhớ.
- Bổ sung kiểm thử cho mốc giờ bắt đầu, giữ nguyên bản nháp khi bị từ chối, đổi lịch, chặn khoảng thời gian sai và luồng sửa bản nháp đến khi có hai vé. Giữ kiểm thử riêng cho xuất bản trực tiếp.

### Kiểm thử

- Dùng Flutter 3.47.6 và Dart 3.13.5. `flutter pub get` thành công. `dart format --output=none --set-exit-if-changed lib test` đạt trên 49 tệp. `flutter analyze --no-pub` không phát hiện vấn đề. `flutter test --no-pub --reporter expanded` đạt 60/60.
- `flutter build apk --release --no-pub` tạo `build/app/outputs/flutter-apk/app-release.apk` (76,2 MB theo Flutter). `apksigner` xác nhận chữ ký v2. Kiểm tra bằng `aapt` và đọc nội dung APK xác nhận API tối thiểu 24, API đích 36, tám ảnh sự kiện và thư viện cho `armeabi-v7a`, `arm64-v8a`, `x86_64`.
- Mã SHA-256 của tệp đã kiểm thử là `9c74f2bd740c8624a0b8ab792450c950ed4c85b6e40728ad7190458611677180`.
- Cài cập nhật bằng `adb install -r` trên máy ảo Pixel 10a, Android 17 (API 37, x86_64). Mở ứng dụng thành công, vé cũ vẫn còn. Tạo bản nháp “Flutter Lab 08”, đổi tên thành “Flutter Lab 08A”, xuất bản, chuyển vai, tìm kiếm, lọc Công nghệ và đặt hai vé giá 120.000 ₫ mỗi vé. Số vé của ban tổ chức tăng từ 0 lên 2, doanh thu mô phỏng tăng từ 0 lên 240.000 ₫.
- Mở hai vé có mã vé riêng và cùng mã đơn. Dùng ZXing đọc QR từ ảnh màn hình, xác nhận hai giá trị khác nhau và từng giá trị giữ nguyên sau khi dừng hẳn rồi mở lại ứng dụng.
- Kiểm tra 22 liên kết tương đối trong tài liệu, bảy đoạn kịch bản liên tiếp với tổng thời lượng dự kiến 220 giây và các tệp bắt buộc của Spec Kit.

### Giới hạn và lưu ý

- Bản release ký bằng khóa debug hiện có để trình diễn trên lớp. Chưa kiểm thử máy Android thật, kiến trúc ARM hoặc iOS. Gradle cảnh báo về quyền truy cập thư viện gốc của Java. Flutter cảnh báo thiếu phông CupertinoIcons, giao diện Android đang dùng Material Icons.
- Đã chạy thử các thao tác trên máy ảo, chưa bấm giờ phần thuyết trình của người trình bày. Sự kiện và vé thử vẫn còn trên máy ảo. Khi lặp lại nên dùng tên mới và so sánh chênh lệch thống kê.
- Đặt vé, doanh thu và QR chỉ để minh họa trên một thiết bị. Chưa có thanh toán hay xác thực vào cổng.

## [DEMO-07] - 2026-12-14

**Trạng thái:** Hoàn thành.

### Hoàn thành

- Cài Spec Kit 1.5.0 cho Codex và lập kế hoạch, đặc tả cùng hướng dẫn kiểm thử trong `specs/001-demo-polish/`.
- Màn Khám phá chỉ giới thiệu sự kiện sắp diễn ra, phân biệt danh sách trống với kết quả lọc trống và hỗ trợ thử lại khi tải lỗi. Bổ sung cách quay về khi mở liên kết thiếu dữ liệu.
- Cải thiện bố cục khi màn hình hẹp hoặc chữ lớn. Phân biệt lỗi đọc số lượng vé với tình trạng hết vé. Ví vé có lối về Khám phá và vẫn hiển thị mã QR đã lưu khi thiếu thông tin sự kiện.
- Ban tổ chức vẫn có thể quản lý sự kiện khi thống kê đặt vé gặp lỗi. Doanh thu mô phỏng bằng 0 hiển thị là `0 ₫`.
- Đặt thời điểm kiểm thử trước giờ diễn ra sự kiện mẫu cho các trường hợp đặt vé hợp lệ. Kiểm thử riêng vẫn xác nhận ứng dụng từ chối đặt vé khi đến giờ bắt đầu.

### Kiểm thử

- Dùng Flutter 3.47.6 và Dart 3.13.5. `flutter pub get` thành công. Kiểm tra định dạng 18 tệp Dart đã thay đổi bằng `dart format --output=none --set-exit-if-changed` đạt. `flutter analyze --no-pub` không phát hiện vấn đề.
- `flutter test --no-pub --reporter expanded` đạt 56/56, gồm luồng đặt vé, xem QR, tạo và xuất bản sự kiện, cập nhật thống kê, xử lý lỗi và bố cục khi tăng cỡ chữ.
- `flutter build apk --debug --target-platform android-x64 --no-pub` thành công. `apksigner verify --verbose` xác nhận chữ ký APK. Cài và khởi chạy thành công trên máy ảo Pixel 10a chạy Android 17 (API 37).
- Trên máy ảo, mở “Đêm nhạc indie bên hiên”, đặt một vé mô phỏng, mở ví và xem mã QR. Dừng hẳn rồi mở lại ứng dụng, kiểm tra vé đã lưu. Sau khi cài bản sửa, xác nhận bảng điều khiển hiển thị `0 ₫` và vẫn mở được vé cũ.
- Rà soát mã nguồn độc lập và kiểm tra các thay đổi bằng `git diff --check`.

### Giới hạn và lưu ý

- Trên máy Windows này, Kotlin gặp lỗi khi mã nguồn và bộ nhớ đệm Pub nằm trên hai ổ đĩa khác nhau. Đã đặt `PUB_CACHE` trên ổ D cho phiên chạy và khởi động lại tiến trình biên dịch Kotlin. Hướng dẫn xử lý có trong `README.md`.
- Bản APK gỡ lỗi dành cho máy ảo Android x64. Chưa kiểm thử iOS. Dữ liệu mẫu có ngày cố định, sự kiện cuối bắt đầu ngày 13/03/2027. Có thể tạo và xuất bản sự kiện mới để tiếp tục thử đặt vé.

## [DEMO-06] - 2026-11-11

**Trạng thái:** Hoàn thành.

### Hoàn thành

- Bổ sung dashboard Organizer với số liệu sự kiện, trạng thái xuất bản, booking/vé và tổng giá trị mô phỏng; thêm luồng chuyển vai trò demo, tạo/sửa sự kiện và kho lưu overlay để giữ nguyên 8 seed events và dữ liệu booking.
- Sửa nhãn chế độ mô phỏng trong dashboard để tự xuống dòng ở màn hình hẹp/cỡ chữ lớn. Cập nhật kiểm thử tab Organizer để khớp nội dung dashboard hiện tại.

### Kiểm thử

- `dart format lib test` — thành công; không còn file cần format.
- `flutter analyze` — thành công, không phát hiện vấn đề.
- `flutter test test/organizer_flow_test.dart --reporter expanded` — điều tra cho thấy sau khi chọn vé, giao diện đã ở trang checkout (nội dung và tiêu đề “Đặt vé mô phỏng” xuất hiện; route được mở bằng `push`, nên `routeInformationProvider` vẫn hiển thị `/discovery`). Nút xác nhận nằm dưới phần đang nhìn thấy trong `ListView` checkout; do danh sách con được dựng lười, finder theo key chưa có widget để `ensureVisible` tìm. Khi dùng text finder, phần tử duy nhất đang dựng là tiêu đề app bar, không phải nút. Sửa test để cuộn checkout đến khi nút thật được dựng, rồi xác nhận booking, vé và thống kê dashboard. Bài test luồng đạt.
- `dart format lib test` — thành công, không có file cần format.
- `flutter analyze` — thành công, không phát hiện vấn đề.
- `flutter test` — cả 48 bài đạt. Bao gồm luồng Organizer → tạo/xuất bản → Discovery → booking → dashboard và kiểm tra giao diện ở kích thước hẹp/cỡ chữ lớn.
- `flutter run -d emulator-5554` — build và khởi chạy ứng dụng trên emulator Android 17/API 37 thành công.
- Chủ dự án xác nhận đã tự hoàn thành đủ 8 bước nghiệm thu thủ công trên Android emulator vào ngày 2026-11-11: vào chế độ Organizer, tạo sự kiện kèm loại vé, xuất bản, tìm trên Discovery, đặt vé mô phỏng, kiểm tra vé phát hành, xác nhận số liệu dashboard, đóng hoàn toàn rồi mở lại ứng dụng và xác nhận sự kiện cùng booking vẫn được lưu. Đây là xác nhận của chủ dự án, không phải thao tác do AI thực hiện.
- Tương tác emulator do AI điều khiển không khả dụng vì native pipe lỗi; chủ dự án đã trực tiếp kiểm thử thay thế và xác nhận toàn bộ bước đạt.

### Giới hạn và lưu ý

- Booking/vé và thống kê vẫn chỉ là dữ liệu mô phỏng cục bộ.

## [DEMO-05] - 2026-11-11

**Trạng thái:** Hoàn thành.

### Hoàn thành

- Mở đặt vé từ chi tiết sự kiện: chọn một loại vé, chọn 1–4 vé, xem tồn cục bộ và tổng tiền VND; hỗ trợ vé miễn phí. Kiểm tra sự kiện còn mở, loại vé thuộc sự kiện, số lượng hợp lệ và tồn kho seed cộng vé đã đặt trên thiết bị.
- Thêm `Booking`, `Ticket`, `BookingRepository` và `BookingService`; xác nhận tạo một booking cùng một vé riêng cho từng đơn vị. Ngăn xác nhận lặp trong lúc đang lưu.
- Lưu dữ liệu bằng `SharedPreferencesAsync` trong `LocalBookingRepository`; dữ liệu JSON thiếu/hỏng được xử lý như ví rỗng, không tự xóa khi đọc.
- Thay màn Vé của tôi bằng ví vé sắp xếp mới nhất trước; thêm trang xác nhận và trang chi tiết vé với QR offline qua `qr_flutter`. QR có payload ngẫu nhiên riêng, tiền tố `eventhub-demo:v1:` và không chứa thông tin cá nhân.
- Cập nhật README về cách thử luồng và cách xóa dữ liệu chủ động từ Cài đặt Android; đánh dấu DEMO-05 trong `TASK.md`.

### Kiểm thử

- `dart format lib test` — thành công.
- `flutter analyze` — không phát hiện vấn đề.
- `flutter test` — cả 39 bài kiểm thử đạt; gồm đơn miễn phí/trả phí, số lượng/giá, tồn kho, QR riêng và không chứa dữ liệu cá nhân, lưu/tải lại, dữ liệu hỏng, ví rỗng, xác nhận lặp, QR widget và luồng điều hướng.
- `flutter run -d emulator-5554` — build và chạy trên Pixel 7 emulator (Android 17/API 37).
- Kiểm tra thủ công: đặt 2 vé trả phí và 2 vé miễn phí; mở ví và hai trang QR, mã QR khác nhau; đóng/khởi động lại ứng dụng và xác nhận cả 5 vé còn trong ví.

### Giới hạn và lưu ý

- Booking và tồn vé chỉ là mô phỏng cục bộ; không có thanh toán thật, đồng bộ giữa thiết bị hoặc bảo vệ chống bán vượt tồn trên nhiều thiết bị.
- QR chỉ là vé minh họa, không được máy chủ xác minh; không triển khai quét hoặc check-in.
- Xóa dữ liệu ứng dụng Android sẽ xóa booking/vé đã lưu trên thiết bị. Không có hành động xóa tự động trong ứng dụng.

## [DEMO-04] - 2026-11-11

**Trạng thái:** Hoàn thành.

### Hoàn thành

- Thay màn Khám phá tạm bằng luồng khám phá lấy dữ liệu qua Riverpod/repository: tìm kiếm không phân biệt dấu và hoa thường trên tiêu đề, danh mục, thành phố, mô tả; xóa truy vấn; lọc danh mục; sự kiện nổi bật và danh sách sắp tới theo thời gian.
- Thêm route `/events/:eventId` với ảnh banner, thời gian, địa điểm, nội dung, đơn vị tổ chức và các loại vé có giá VND; sự kiện không tồn tại có trạng thái riêng.
- Thêm nút xem vé để cuộn đến danh sách vé. Nút đặt vé được vô hiệu hóa và ghi rõ phần đặt vé thuộc DEMO-05.
- Tạo và đóng gói 8 ảnh minh họa riêng cho sự kiện trong `assets/images/events/`; ghi nguồn, ngày tạo và cách dùng/fallback trong README của thư mục asset. Không dùng ảnh stock bên ngoài.
- Cập nhật README và đánh dấu DEMO-04 trong `TASK.md`.

### Kiểm thử

- `dart format lib test` — thành công.
- `flutter analyze` — không phát hiện vấn đề.
- `flutter test` — cả 31 bài kiểm thử đạt; gồm tìm kiếm/lọc, chi tiết, không tìm thấy, Back, trạng thái tải, ảnh cục bộ và fallback.
- Kiểm tra widget ở chiều rộng 320, 360, 390, 430 px và cỡ chữ 1,5x.
- `flutter run -d emulator-5554` — build và khởi chạy thành công trên Pixel 7 emulator (Android 17/API 37); đã xem trực quan màn Khám phá và chi tiết sự kiện.

### Giới hạn và lưu ý

- Dữ liệu vẫn là mock cục bộ; chưa có backend hoặc đăng ký/đặt vé. Thao tác đặt vé đang tắt có chủ đích cho đến DEMO-05.
- Ngày sự kiện dùng seed data hư cấu và thời gian cố định; danh sách sắp tới loại bỏ sự kiện đã qua.
- Ảnh là hình minh họa được tạo cho dự án, không phải ảnh chụp địa điểm hay poster chính thức.

## [DEMO-03] - 2026-11-11

**Trạng thái:** Hoàn thành.

### Hoàn thành

- Tạo model `Event`, `TicketType`, danh mục và trạng thái; kiểm tra khoảng thời gian, giá vé, sức chứa, số vé đã bán và quan hệ vé-sự kiện.
- Bổ sung hợp đồng `EventRepository`, `MockEventRepository` và provider Riverpod để có thể thay implementation sau này.
- Chuẩn bị 8 sự kiện mẫu hư cấu, 15 loại vé thuộc 7 danh mục; dữ liệu dùng thời gian UTC cố định và có cả vé miễn phí lẫn vé trả phí.
- Không thêm ảnh không rõ giấy phép hoặc phụ thuộc mạng. Để `bannerAssetPath` trống và kiểm tra ảnh minh họa dự phòng cục bộ sẵn có của `AppEventCard`.
- Cập nhật README hướng dẫn chỉnh seed data; đánh dấu DEMO-03 trong `TASK.md`.

### Kiểm thử

- `dart format lib test` — thành công.
- `flutter analyze` — không phát hiện vấn đề.
- `flutter test` — cả 15 bài kiểm thử đạt, gồm kiểm tra repository, dữ liệu, validation, ảnh dự phòng, điều hướng và giao diện.
- `flutter run -d emulator-5554` — ứng dụng build và khởi chạy thành công trên Pixel 7 emulator (Android 17/API 37).

### Giới hạn và lưu ý

- Dữ liệu hoàn toàn cục bộ, không gọi backend hoặc mạng; cả 8 sự kiện mẫu hiện ở trạng thái đã xuất bản.
- Chưa có banner ảnh thật; thẻ dùng fallback hình minh họa. Có thể bổ sung ảnh được cấp phép sau này bằng `bannerAssetPath`.
- Không triển khai màn Khám phá, tìm kiếm, bộ lọc hoặc chi tiết sự kiện; các phần đó thuộc DEMO-04.

## [DEMO-02] - 2026-11-11

**Trạng thái:** Hoàn thành.

### Hoàn thành

- Áp dụng hướng thiết kế Indigo — Modern Event với màu chính `#4F46E5`, màu nhấn `#7C3AED`, nền sáng và chữ có độ tương phản rõ.
- Tập trung token màu sắc, kiểu chữ, khoảng cách và bo góc; cấu hình theme Material 3 cho màn hình sáng.
- Tạo các thành phần dùng chung: nút, trường nhập, chip danh mục, tiêu đề mục, thẻ sự kiện có ảnh dự phòng và trạng thái trống.
- Làm mới ba màn hình Khám phá, Vé của tôi, Ban tổ chức và thanh điều hướng dưới.
- Thêm trang xem trước thành phần chỉ trong bản debug; không thêm thư viện phụ thuộc.
- Ghi nhận lựa chọn giao diện trong `PLAN.md`, cập nhật `TASK.md` và hướng dẫn xem trước trong `README.md`.

### Kiểm thử

- `dart format lib test` — thành công.
- `flutter analyze` — không phát hiện vấn đề.
- `flutter test` — cả 5 bài kiểm thử đạt; gồm điều hướng, showcase, trạng thái nút, bốn chiều rộng màn hình và cỡ chữ 1,5x.
- `flutter run -d emulator-5554` — khởi chạy thành công trên Pixel 7 emulator (Android 17/API 37).
- Kiểm tra trực quan màn hình Khám phá, Vé của tôi, Ban tổ chức và showcase; thao tác Back từ showcase trở về đúng tab Ban tổ chức.

### Giới hạn và lưu ý

- Chỉ hỗ trợ light theme; dark theme được để dành cho task sau.
- Nội dung ba tab vẫn là trạng thái trống, chưa có dữ liệu sự kiện hay nghiệp vụ.
- Trang showcase chỉ xuất hiện trong bản debug qua biểu tượng bảng màu trên thanh tiêu đề.
- Một số Android SDK license vẫn còn cảnh báo trong `flutter doctor`; emulator vẫn build và chạy ứng dụng được.

## [DEMO-01] - 2026-11-11

**Trạng thái:** Hoàn thành theo báo cáo triển khai; chưa kiểm tra độc lập mã nguồn.

### Hoàn thành

- Khởi tạo dự án Flutter `eventhub_app`, Git nhánh `main`, cấu trúc Android và iOS.
- Thiết lập Material 3, giao diện tiếng Việt, Riverpod 3.5.0 và go_router 18.1.4.
- Tạo ba màn hình tạm: Khám phá, Vé của tôi, Ban tổ chức; thanh điều hướng dưới hoạt động.
- Bổ sung widget test, `README.md` và `docs/demo_scope.md`.

### Kiểm thử

- `flutter pub get` — thành công.
- `dart format .` — thành công.
- `flutter analyze` — không phát hiện vấn đề.
- `flutter test` — toàn bộ bài kiểm thử đạt.
- `flutter build apk --debug --target-platform android-x64` — thành công.
- `flutter run -d emulator-5554` — chạy được trên Pixel 7 emulator, hiển thị màn hình Khám phá.

### Giới hạn và lưu ý

- Các màn hình còn là giao diện tạm; chưa có dữ liệu sự kiện, đăng nhập, đặt vé, QR/check-in, Supabase hoặc Gemini.
- APK debug được tạo cho Android x64, phù hợp emulator hiện tại.
- Một số giấy phép Android SDK chưa được chấp nhận; iOS chưa được chạy thử.
- Kết quả trên được ghi lại từ báo cáo người triển khai, chưa phải kết quả kiểm thử độc lập.


