# Trình diễn EventHub v0.1 trong 3 phút 40 giây

Mục tiêu là theo dõi một sự kiện từ lúc còn là bản nháp đến khi có hai vé trong ví và thấy số liệu thay đổi ở phía ban tổ chức. Dùng cùng một thiết bị cho cả hai vai.

## Chuẩn bị trước giờ trình bày

1. [Cài APK và mở EventHub](../README.md#cài-apk-trên-android). Trong **Khám phá**, xóa từ khóa cũ và chọn **Tất cả** nếu có bộ lọc.
2. Chạm biểu tượng vai trò ở góc trên bên phải, chọn **Ban tổ chức · Demo**. Ghi lại **Vé đã đặt** và **Doanh thu mô phỏng** để đối chiếu cuối buổi.
3. Chạm **Tạo sự kiện**. Nhập thông tin dưới đây, chọn **Bản nháp** rồi nhấn **Lưu bản nháp**. Khi chạy lại với tên mới như `Flutter Lab 09`, dùng `Flutter Lab 09A` ở cả bước đổi tên, tìm kiếm và mở vé.

| Trường | Giá trị gợi ý |
| --- | --- |
| Tên sự kiện | Flutter Lab 08 |
| Mô tả ngắn | Cùng xây dựng ứng dụng đầu tiên |
| Nội dung chi tiết | Thực hành thiết kế màn hình và điều hướng với Flutter. |
| Danh mục và ảnh | Công nghệ, giữ ảnh mặc định |
| Tên địa điểm, địa chỉ, thành phố | Hội trường A, 12 Phố Demo, Hà Nội |
| Bắt đầu và kết thúc | Giữ lịch mặc định từ 09:00 đến 12:00 sau 7 ngày |
| Tên loại vé, giá vé và sức chứa | Vé tham dự, `120000` đồng, `100` chỗ |

Kiểm tra giá ngay khi tạo vì màn hình **Sửa** giữ nguyên loại vé. Để sẵn màn hình **Ban tổ chức**. Phần chuẩn bị này nằm ngoài thời lượng trình bày.

## Kịch bản trực tiếp

| Thời gian | Thao tác | Lời dẫn gợi ý |
| --- | --- | --- |
| 0:00–0:25 | Chỉ vào hai số liệu đã ghi và bản nháp trong **Sự kiện của tôi**. | “Nếu lớp mình tổ chức một buổi thực hành Flutter, làm sao biết bao nhiêu bạn đã đặt vé? Em sẽ thử cả hai vai trên cùng một máy. Mọi thao tác trong bản này đều là mô phỏng.” |
| 0:25–1:00 | Nhấn **Sửa** trên bản nháp. Thêm chữ A vào tên thành **Flutter Lab 08A**. Kiểm tra ngày bắt đầu còn ở tương lai. Đổi **Trạng thái** sang **Đã xuất bản** rồi nhấn **Lưu thay đổi**. | “Em đã tạo bản nháp với giá 120 nghìn đồng một vé. Bây giờ em đổi tên buổi học và xuất bản. Chỉ sự kiện đã công bố và chưa bắt đầu mới xuất hiện trong danh sách sắp diễn ra.” |
| 1:00–1:35 | Tại **Khám phá**, mở menu vai trò, chọn **Người tham dự · Demo**. Tìm `Flutter Lab 08A`, chọn **Công nghệ** và mở thẻ sự kiện. | “Em chuyển sang vai người tham dự. Người học có thể tìm theo tên, lọc theo chủ đề rồi kiểm tra lịch, địa điểm và nội dung trước khi chọn vé.” |
| 1:35–2:15 | Nhấn **Xem các loại vé** rồi **Chọn vé**. Chạm **+** một lần, chỉ vào tổng tiền và nhấn **Xác nhận đặt vé**. Dừng ở màn hình xác nhận. | “Em đặt hai vé cùng loại. Hai lần 120 nghìn là 240 nghìn đồng. Ứng dụng tạo một mã đơn cho cả lần đặt. Không có khoản tiền nào được thu.” |
| 2:15–3:00 | Chọn **Xem vé của tôi**. Mở vé đầu tiên của **Flutter Lab 08A**, chỉ vào mã vé, mã đơn và QR. Quay lại ví, mở vé thứ hai rồi trở lại ví. | “Hai vé có chung mã đơn, nhưng mỗi người có một mã vé và QR riêng. Vé được lưu trên thiết bị. QR này chỉ dùng để minh họa, chưa có máy chủ xác thực người vào cổng.” |
| 3:00–3:25 | Từ ví, mở menu vai trò và chọn **Ban tổ chức · Demo**. Đối chiếu với hai số ban đầu. | “Số vé đã đặt tăng hai và doanh thu mô phỏng tăng 240 nghìn đồng. Đây là số liệu từ các đơn trên máy này cho sự kiện của ban tổ chức.” |
| 3:25–3:40 | Giữ màn hình thống kê để xin nhận xét. | “Ở phiên bản tiếp theo, thầy cô muốn nhóm ưu tiên cải thiện bước chọn vé hay quy trình kiểm tra vé tại cổng? Vì sao ạ?” |

## Khi cần chạy lại

- Nếu sự kiện không xuất hiện, xóa từ khóa, chọn **Tất cả**, kiểm tra đúng tên mới và trạng thái **Đã xuất bản**. Với bản nháp quá hạn, chỉnh cả giờ bắt đầu lẫn kết thúc sang ngày tới rồi lưu lại.
- Nếu đã hết vé hoặc giá nhập sai, tạo bản nháp mới theo bảng trên. Có thể chuẩn bị sẵn bản nháp thứ hai với tên khác. Các sự kiện mẫu có lịch cố định nên có thể đã qua ngày.
- Nếu ví đã có vé, tìm đúng tên sự kiện vừa sửa. So sánh mức tăng với số ban đầu, không cần xóa dữ liệu máy. Đổi vai bằng menu trên cùng vì chạm tab dưới chỉ chuyển màn hình.
