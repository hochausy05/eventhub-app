# Đo tải đồng bộ theo sự kiện

Thử nghiệm chạy trên PostgreSQL 17.5 **cục bộ**, không dùng dữ liệu dự án Supabase. Đây là phép đo RPC và giao dịch cơ sở dữ liệu, chưa đo Realtime, Flutter, độ trễ mạng hay thanh toán. Các tệp trong `supabase/benchmarks` chỉ dành cho cơ sở dữ liệu thử nghiệm trống, tuyệt đối không chạy lên dự án thật.

## Phương pháp

- Áp dụng migration đồng bộ gốc và check-in; tạo 100 sự kiện, mỗi sự kiện có một loại vé giá 120.000, sức chứa 1.000.000; tạo 64 tài khoản thử.
- `pgbench`: 16 kết nối, 4 luồng, 8 giây mỗi lần, 2 lần mỗi trường hợp, hạt giống ngẫu nhiên 12345. Mỗi giao dịch gọi RPC đặt 1 vé với mã yêu cầu mới.
- Đo hai trường hợp: chọn ngẫu nhiên 100 sự kiện, hoặc cùng chọn một sự kiện. Áp dụng migration mới rồi đo lại cùng tập lệnh. Các lần trước chạy trước các lần sau nên kích thước bảng, bộ nhớ đệm và tải máy không hoàn toàn giống nhau. Đây là thử nghiệm ngắn có tính tham khảo, không phải cam kết hiệu năng máy chủ Supabase.

| Tình huống | Trước: TPS hai lần | Sau: TPS hai lần | Trung bình trước → sau | Độ trễ trung bình trước → sau |
|---|---|---|---|---|
| 100 sự kiện | 4.317; 4.271 | 12.281; 12.100 | 4.294 → 12.190, khoảng 2,84 lần | 3,73 → 1,31 ms |
| Cùng một sự kiện | 2.116; 2.237 | 1.935; 1.943 | 2.177 → 1.939, giảm khoảng 11% | 7,36 → 8,25 ms |

Không có giao dịch pgbench thất bại trong bốn cặp đo. Với cùng một loại vé, khóa tồn kho vẫn cần thiết và chi phí ghi thêm marker cá nhân có thể làm chậm: tối ưu này không giải quyết nút thắt một sự kiện nóng.

Kiểm tra cạnh tranh khác dùng 16 kết nối gửi 320 yêu cầu cho 20 vé: kết quả cuối có 20 vé đã giữ, 20 đơn và 20 vé, không vượt sức chứa. Các yêu cầu hết vé được hàm kiểm thử ghi nhận là `sold_out`, không phải giao dịch thành công mua vé.

## Tạo lại môi trường thử

Chỉ dùng một PostgreSQL cục bộ riêng, tài khoản đủ quyền và cơ sở dữ liệu trống. Tạo database, sửa các tham số kết nối rồi chạy theo thứ tự:

```powershell
psql -v ON_ERROR_STOP=1 -f supabase/benchmarks/setup.sql
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261214142556_eventhub_sync.sql
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261222094927_eventhub_checkin.sql
psql -v ON_ERROR_STOP=1 -f supabase/benchmarks/seed.sql
pgbench -n -c 16 -j 4 -T 8 --random-seed=12345 -f supabase/benchmarks/many.sql
pgbench -n -c 16 -j 4 -T 8 --random-seed=12345 -f supabase/benchmarks/hot.sql
psql -v ON_ERROR_STOP=1 -f supabase/migrations/20261222120000_eventhub_per_event_sync.sql
pgbench -n -c 16 -j 4 -T 8 --random-seed=12345 -f supabase/benchmarks/many.sql
pgbench -n -c 16 -j 4 -T 8 --random-seed=12345 -f supabase/benchmarks/hot.sql
psql -v ON_ERROR_STOP=1 -f supabase/benchmarks/race-setup.sql
pgbench -n -c 16 -j 4 -t 20 -f supabase/benchmarks/race.sql
```

Các thông số kết nối như `PGHOST`, `PGPORT`, `PGUSER`, `PGDATABASE` phải trỏ tới cơ sở dữ liệu thử. `setup.sql` tạo schema `auth` giả và publication tối thiểu, không thay thế môi trường Supabase thật.

## Chuyển đổi

Migration mới ngừng cập nhật `eh_sync` cũ; các bản web hoặc app cũ sẽ không nhận được thay đổi mới qua Realtime hoặc kiểm tra 30 giây. Cần phối hợp cập nhật tất cả client với migration; giữ nguyên bảng cũ chỉ để phục vụ kế hoạch hoàn tác, không tự duy trì khả năng đồng bộ cho bản cũ. Sau chuyển đổi cần kiểm thử web, Android, nhiều tài khoản và mất/kết nối lại trên Supabase thật. Marker `ever_public` giữ ID và các phiên bản ngẫu nhiên của sự kiện từng công khai để gửi thay đổi khi sự kiện bị gỡ xuất bản; marker bản nháp chưa từng công khai theo RLS của sự kiện. Marker người dùng chỉ hiển thị cho chính người đó.

Khi máy chủ chưa có bảng đồng bộ mới, client có chế độ dự phòng sử dụng `eh_sync` cũ; nếu chỉ gặp lỗi quyền hoặc lỗi mạng thì không tự chuyển chế độ. Sau khi áp dụng migration, khởi động lại client đang chạy ở chế độ dự phòng để dùng marker theo sự kiện.
