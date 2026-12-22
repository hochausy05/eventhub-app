# Gợi ý AI, sử dụng offline và ký Android

## Gemini

Đặt `GEMINI_API_KEY` trong Supabase Edge Functions Secrets, không đưa khóa vào mã nguồn hoặc ứng dụng. Hàm `recommend-events` yêu cầu đăng nhập, gửi sở thích và danh sách sự kiện công khai sắp diễn ra tới Gemini, và chỉ trả về các mã sự kiện thuộc danh sách đó. Mặc định giới hạn 5 lượt/phút và 30 lượt/ngày cho mỗi tài khoản. Có thể cấu hình `GEMINI_MODEL` ở phía máy chủ nếu cần đổi model. Chạy migration `eventhub_ai_quota` trước khi triển khai hàm.

## Lịch sử migration

Hai migration AI và phiên bản sự kiện có số phiên bản khớp với lịch sử của dự án Supabase hiện tại. Migration `20261222120000_eventhub_per_event_sync.sql` vẫn chưa được áp dụng theo yêu cầu. Lịch sử migration đồng bộ ban đầu của dự án đã khác tên phiên bản giữa máy và Supabase; không chạy `supabase db push` hàng loạt cho tới khi đối chiếu và thống nhất lịch sử, vì có thể chạy lại migration cũ hoặc áp dụng migration đang hoãn.

## Android offline

Sau khi người dùng đã đăng nhập và xem dữ liệu lúc có mạng, ứng dụng lưu ảnh chụp sự kiện, vé, QR và trạng thái check-in trong bộ nhớ được bảo vệ theo từng tài khoản trên Android. Ảnh chụp hết hạn sau 7 ngày, nên thông tin có thể cũ hơn máy chủ. Bản web và iOS chưa có bộ nhớ offline này.

Chỉnh sửa sự kiện nháp đã tải và có phiên bản được lưu vào hàng đợi khi mất mạng, sau đó thử đồng bộ khi kết nối trở lại. Nếu phía máy chủ có phiên bản mới hơn hoặc quyền đã thay đổi, chỉnh sửa được giữ lại để xem và xử lý, không tự ghi đè. Migration `eventhub_event_versions` cung cấp kiểm tra phiên bản; ứng dụng cũ vẫn dùng đường lưu cũ và có thể ghi đè nếu tiếp tục được sử dụng. Việc tạo sự kiện mới, xuất bản, đặt vé, thanh toán và check-in cần kết nối; ứng dụng không xác nhận giả khi offline. Không hỗ trợ đồng bộ check-in offline.

Các bản nháp chưa đồng bộ được giữ riêng theo tài khoản cả khi đăng xuất để tránh mất dữ liệu; cần đăng nhập lại đúng tài khoản để đồng bộ. Dữ liệu đã tải khác được xóa khi đăng xuất.

## Ký APK

Tạo `key.properties` ngoài kho Git với các trường `storeFile`, `storePassword`, `keyAlias`, `keyPassword`; đặt biến môi trường `EVENTHUB_KEY_PROPERTIES` tới tệp đó trước khi chạy `flutter build apk --release`. Trên máy Windows đã cấu hình cho dự án này, cả keystore và tệp thuộc tính nằm trong `D:\EventHub-release-private`. Sao lưu an toàn cả hai tại vị trí riêng. Mất keystore hoặc mật khẩu có thể ngăn cập nhật các bản phát hành dùng cùng khóa. Không tải các tệp đó lên Git hay chia sẻ mật khẩu trong chat.

APK release đã ký khác chữ ký bản debug; không gỡ bản đã cài nếu cần giữ dữ liệu. Dùng thiết bị hoặc máy ảo thử nghiệm khác khi kiểm tra cài đặt release lần đầu.

## Kết quả kiểm thử ngày 22/12/2026

- `flutter test --coverage`: 93 kiểm thử thành công; 3.036/3.738 dòng được công cụ ghi nhận đã chạy (81,22%). Tỷ lệ chỉ tính những tệp có trong báo cáo LCOV, không suy rộng sang tệp không được ghi nhận. `flutter analyze --no-pub` không báo lỗi.
- Các bài thử Node kiểm tra đầu vào và lọc kết quả AI đều đạt; thử SQL kiểm tra giới hạn lượt gọi và phát hiện xung đột đạt trên PostgreSQL cục bộ, kiểm tra xung đột trên Supabase cũng đạt trong giao dịch tự hoàn tác.
- Trên máy ảo Android, sau khi tắt Wi-Fi và dữ liệu di động rồi khởi động lại ứng dụng, danh sách sự kiện, ví vé và trạng thái check-in đã tải được từ cache. Đã sửa bản nháp `QA Offline Sync Test_OFFLINE` khi máy ảo mất mạng; khi kết nối lại, máy chủ nhận tiêu đề mới và tăng phiên bản từ 1 lên 2. Bản nháp vẫn chưa xuất bản. Bài thử tự động kiểm tra giữ bản nháp khi xung đột; chưa xác nhận quy trình này trên điện thoại thật.
- Ba yêu cầu Gemini thực tế liên tiếp mất 16,14; 7,11 và 8,92 giây, mỗi lần trả về 3 gợi ý. Mẫu nhỏ, phụ thuộc mạng và tải dịch vụ.
- Android emulator x86_64, bản Flutter profile: PSS quan sát khoảng 148,8–158,6 MiB. Trong 10 thao tác vuốt, 126 khoảng giữa các khung hình hoạt động do SurfaceFlinger ghi nhận cho khoảng 41,0 khung hình/giây, trung vị 19,0 ms và p95 47,2 ms. Số đo phụ thuộc máy chủ chạy máy ảo, chỉ áp dụng mẫu cuộn này; không đại diện thiết bị thật. `gfxinfo` không ghi nhận khung hình Flutter nên không dùng chỉ số đó.
- APK release được ký bằng keystore riêng và xác thực bằng `apksigner`; chưa kiểm tra cài đặt release trên điện thoại thật. Thanh toán vẫn mô phỏng.
