# Phạm vi EventHub Demo v0.1

Bản Android dùng để giảng viên đánh giá hành trình đặt vé và quản lý sự kiện trước khi nhóm chốt yêu cầu cho bản đầy đủ.

[Cài đặt và chạy](../README.md) · [Kịch bản 3 phút 40 giây](demo_script.md) · [Trạng thái công việc](../TASK.md)

## Người xem có thể thử gì?

| Hạng mục | Thao tác trong bản demo |
| --- | --- |
| DEMO-01 đến DEMO-03 | Mở ba tab giao diện tiếng Việt, xem dữ liệu và ảnh minh họa của tám sự kiện hư cấu. |
| DEMO-04 | Tìm sự kiện sắp diễn ra theo từ khóa, lọc theo danh mục và mở thông tin chi tiết. |
| DEMO-05 | Chọn một loại vé, đặt từ một đến bốn vé trong giới hạn còn lại, xem tổng tiền và mở từng QR trong ví. |
| DEMO-06 | Đổi vai bằng menu trên cùng. Tạo bản nháp với một loại vé, sửa thông tin sự kiện, xuất bản và so sánh thống kê trước và sau khi đặt vé. |
| DEMO-07 | Thử tìm kiếm không có kết quả, quay lại danh sách, phóng to chữ và kiểm tra bố cục trên màn hình hẹp. |
| DEMO-08 | Cài APK, chạy kịch bản hai vai và mở lại ứng dụng để kiểm tra vé đã lưu. |

## Cách đọc kết quả

- **Khám phá** chỉ liệt kê các sự kiện đã xuất bản, chưa đến giờ bắt đầu. Lịch mẫu là cố định. Tạo một sự kiện có ngày bắt đầu trong tương lai để trình bày sau khi các sự kiện mẫu đã diễn ra.
- **Vé của tôi** hiển thị vé mới trước. Các vé của cùng một đơn dùng chung mã đơn, mỗi vé có mã vé và QR riêng.
- **Ban tổ chức** chỉ tính số vé và doanh thu mô phỏng của các đơn đã xác nhận cho sự kiện thuộc ban tổ chức demo trên thiết bị hiện tại. Đặt vé sự kiện mẫu của đơn vị khác không làm tăng hai chỉ số này.

## Giới hạn

Đổi vai chỉ mô phỏng giao diện. Sự kiện, đơn và vé lưu cục bộ, chưa đồng bộ giữa các máy. Không có đăng nhập, phân quyền thật, thanh toán, quét hoặc xác thực QR tại cổng. Chưa tích hợp Supabase hay Gemini. Chưa kiểm thử iOS.

Các yêu cầu sau buổi nhận xét sẽ được ghi nhận ở giai đoạn tiếp theo trong [kế hoạch dự án](../PLAN.md).
