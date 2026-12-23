# Quản lý trạng thái sự kiện và hồ sơ

Trong trang quản trị, menu của sự kiện có các thao tác sau:

- **Dừng bán vé:** sự kiện vẫn có thể xuất hiện trong danh sách; không nhận lượt đặt mới. Có thể mở bán lại trước giờ bắt đầu.
- **Xóa khỏi danh sách:** yêu cầu xác nhận và ẩn sự kiện khỏi danh sách công khai. Đây là xóa mềm: thông tin sự kiện, vé, đơn hàng, check-in và thống kê được giữ lại. Người đã có vé vẫn xem được thông tin vé.
- **Khôi phục hiển thị:** chuyển sự kiện đã ẩn về trạng thái dừng bán; quản trị viên cần chọn mở bán lại riêng nếu muốn tiếp tục nhận đơn.
- **Đã kết thúc:** được xác định theo thời gian kết thúc, không phải thao tác xóa. Sự kiện đã ẩn tiếp tục được đánh dấu đã ẩn trong quản trị.

Giao dịch Sandbox đã tạo trước khi dừng bán hoặc ẩn vẫn có thể được xác nhận khi nhà cung cấp phản hồi; thao tác trạng thái không tự hoàn tiền hoặc hủy giao dịch. Tác vụ dừng bán/ẩn/khôi phục yêu cầu kết nối và quyền admin. Máy chủ kiểm tra phiên bản sự kiện để tránh ghi đè thay đổi đồng thời. Cập nhật web/app trước khi dùng trạng thái mới vì bản cũ có thể không hiểu trạng thái `stopped` hoặc `hidden`.

Hồ sơ cá nhân hiển thị email và vai trò đăng nhập; họ tên và số điện thoại liên hệ được người dùng cập nhật trong metadata tài khoản Supabase Auth. Số điện thoại là thông tin liên hệ, không phải số đã được xác minh. Tính năng này không đổi email, mật khẩu hoặc quyền tài khoản và cần kết nối khi lưu.
