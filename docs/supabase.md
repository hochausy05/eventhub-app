# EventHub trên Supabase

Dự án [EventHub](https://supabase.com/dashboard/project/pcrzsubknaiwllxkjjla) dùng chung cho Android và web. Tám sự kiện mẫu có sẵn trong cơ sở dữ liệu. Người dùng cần đăng nhập để đọc dữ liệu. Vé và đơn cũ trong chế độ cục bộ vẫn nằm trên thiết bị đã tạo chúng.

## Cấp quyền quản trị sau

Khi chưa cấu hình [SMTP riêng](https://supabase.com/docs/guides/auth/auth-smtp), Supabase chỉ gửi email xác nhận tới địa chỉ thành viên của nhóm dự án. Dùng email của bạn trong nhóm để thử. Để mở đăng ký cho người tham dự bên ngoài, cấu hình SMTP và địa chỉ chuyển hướng xác nhận trước. Không cấp quyền quản lý dự án cho người tham dự để nhận email.

1. Dùng **Đăng ký** trong EventHub rồi xác nhận email. Nếu trình duyệt chuyển về trang cục bộ sau khi xác nhận, quay lại EventHub và đăng nhập. Trong [Authentication → Users](https://supabase.com/dashboard/project/pcrzsubknaiwllxkjjla/auth/users), kiểm tra email và sao chép UUID của đúng tài khoản đã xác nhận.
2. Mở [SQL Editor](https://supabase.com/dashboard/project/pcrzsubknaiwllxkjjla/sql/new) bằng tài khoản quản lý dự án. Thay `UUID_CUA_TAI_KHOAN` bằng UUID vừa kiểm tra. Chạy câu lệnh sau cho duy nhất tài khoản được chọn.

```sql
insert into public.eh_staff (user_id, role)
select id, 'admin'
from auth.users
where id = 'UUID_CUA_TAI_KHOAN'::uuid and email_confirmed_at is not null
on conflict (user_id) do update set role = excluded.role
returning user_id, role;
```

3. Kiểm tra kết quả có đúng một dòng với vai trò `admin`. Nếu không có dòng nào, kiểm tra lại UUID và trạng thái xác nhận email.
4. Đăng xuất rồi đăng nhập lại trên [web](http://127.0.0.1:8078/#/admin) để tải quyền mới. Nếu đang ở Khám phá, dùng biểu tượng bảng điều khiển trên thanh tiêu đề.

Người đăng ký mới chỉ có quyền người tham dự. Để cấp quyền tổ chức sự kiện cho một tài khoản khác, dùng đúng UUID của người đó và thay `'admin'` bằng `'organizer'`. Mỗi tài khoản chỉ có một vai trò nhân sự. Quyền quản trị ứng dụng tách biệt với quyền quản lý dự án Supabase. Ứng dụng không có chức năng tự cấp quyền.

## Tạo bản dựng

Máy đã cấu hình dùng tệp `.env.supabase.json` ở thư mục gốc. Git bỏ qua tệp này. Trên máy khác, lấy Project URL và **Publishable key** từ mục Connect của dự án và tạo tệp theo mẫu dưới đây. Chỉ dùng khóa công khai dành cho ứng dụng. Không đưa khóa bí mật, khóa `service_role`, chuỗi kết nối hoặc mật khẩu cơ sở dữ liệu vào bản dựng.

```json
{
  "SUPABASE_URL": "https://pcrzsubknaiwllxkjjla.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_..."
}
```

```bash
flutter pub get
flutter run --dart-define-from-file=.env.supabase.json
flutter build apk --release --no-pub --dart-define-from-file=.env.supabase.json
flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define-from-file=.env.supabase.json
python -m http.server 8078 --bind 127.0.0.1 --directory build/web
```

Bản đồng bộ cần mạng. Lệnh `flutter run --dart-define=EVENTHUB_LOCAL=true` mở riêng chế độ trình diễn cục bộ với menu đổi vai. Nếu bản đồng bộ thiếu cấu hình, màn hình khởi động báo lỗi để tránh ghi nhầm vào kho cục bộ.

## Kiểm tra đồng bộ

1. Trên web với tài khoản quản trị, tạo một sự kiện bắt đầu trong tương lai, giá 120.000 ₫, sức chứa 2, rồi xuất bản.
2. Trên Android, đăng nhập bằng một tài khoản người tham dự. Mở Khám phá, tìm sự kiện vừa tạo và đặt hai vé. Kiểm tra tổng 240.000 ₫, mã đơn và hai vé khác nhau trong ví.
3. Trên web, mở Đơn đặt vé. Kiểm tra tổng đơn và số vé còn lại. Khi mất kết nối Realtime, chờ lần kiểm tra tiếp theo trong khoảng 30 giây hoặc làm mới. Đăng nhập bằng tài khoản người mua trên thiết bị khác để kiểm tra ví.
4. Đăng nhập bằng tài khoản người tham dự khác. Ví phải tách biệt, không đặt thêm được vé đã hết và không mở được trang quản trị.

## Dữ liệu và kiểm thử

- Đã áp dụng [lược đồ](../supabase/migrations/20261214142556_eventhub_sync.sql) và [dữ liệu mẫu](../supabase/seed.sql) qua SQL Editor cho dự án này. Không chạy lại lược đồ trên dự án hiện tại. Nếu quản lý bằng CLI về sau, đối chiếu lịch sử migration trước khi đẩy. Với dự án Supabase trống, chạy lược đồ, sau đó chạy dữ liệu mẫu. Lệnh `dart run tool/eventhub_seed.dart` tạo lại tệp mẫu từ danh mục cục bộ.
- [Kiểm thử SQL](../supabase/tests/eventhub_sync.sql) chạy trong SQL Editor với vai trò postgres. Kiểm thử tạo người dùng tạm, chuyển sang quyền authenticated và kiểm tra quyền đọc, ghi, giới hạn vé, giá bán, yêu cầu lặp, số liệu quản trị và quyền riêng tư QR. Cuối cùng `rollback` hủy toàn bộ thay đổi của bài kiểm thử.
- `eh_save_event` kiểm tra vai trò và chủ sở hữu. `eh_book_event` tính tổng tiền theo giá máy chủ, khóa loại vé và ghi đơn cùng từng vé trong một giao dịch. Dùng lại mã yêu cầu khi thử lại cùng số lượng trong cùng màn hình đặt vé. Nếu mất kết nối khi gửi, kiểm tra ví trước khi tạo đơn mới.
- Realtime chỉ phát mã thay đổi của `eh_sync`. Ứng dụng đọc lại dữ liệu theo chính sách RLS. Sau khi đổi quyền nhân sự, cần đăng nhập lại. Các thao tác ghi từ ứng dụng phải đi qua hai hàm trên để cập nhật mã thay đổi.
- Chưa triển khai thanh toán thật, kiểm soát vào cửa hay gửi email bằng tên miền riêng. Trước khi mở đăng ký rộng rãi, cấu hình địa chỉ trang đích xác nhận và dịch vụ SMTP phù hợp cho dự án.

## Check-in mô phỏng

Migration `supabase/migrations/20261222094927_eventhub_checkin.sql` bổ sung bảng check-in và RPC cho admin hoặc ban tổ chức sở hữu sự kiện. Chỉ áp dụng một lần sau migration đồng bộ; kiểm tra lịch sử migration trước khi triển khai sang dự án khác. Kiểm thử bằng `supabase/tests/eventhub_checkin.sql`; bài kiểm thử dùng giao dịch rollback.

QR vé là mã mang quyền sử dụng và có thể bị sao chép. Lượt quét đầu tiên được ghi trên máy chủ, lượt tiếp theo bị báo trùng; không coi đây là xác thực danh tính hoặc kiểm soát ra vào cho sự kiện thật. Không dùng chế độ cục bộ để check-in.

Ở dự án hiện tại `orjrelpvyicjagopsylf`, migration đồng bộ ban đầu được MCP ghi với phiên bản `20261222082111`, khác tên tệp gốc `20261214142556`. Cần đối chiếu và xử lý lịch sử migration trước khi dùng `supabase db push`; không áp dụng lại lược đồ đã tồn tại.

## Đồng bộ theo sự kiện (đã chuẩn bị)

Xem [báo cáo kiểm thử và hướng dẫn chuyển đổi](sync-performance.md). Migration `20261222120000_eventhub_per_event_sync.sql` và client tương ứng cần được triển khai đồng thời; các client cũ vẫn đọc `eh_sync` sẽ ngừng tự đồng bộ khi migration có hiệu lực. Kiểm thử SQL `supabase/tests/eventhub_sync.sql` hiện cần chạy sau migration mới.
