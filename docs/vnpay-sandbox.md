# VNPay Sandbox

Chỉ dành cho môi trường thử nghiệm. Các vé và số liệu trong EventHub vẫn là mô phỏng; không chuyển cấu hình này sang môi trường thu tiền thật.

## Lấy thông tin kết nối

1. Truy cập <https://sandbox.vnpayment.vn/devreg/> và đăng ký Merchant môi trường test. Điền thông tin website, email liên hệ và các trường theo biểu mẫu VNPay; chờ email/cấp quyền từ VNPay.
2. Lấy mã website **TMN Code** (`vnp_TmnCode`) và **Hash Secret** (`vnp_HashSecret`) do VNPay cấp. Nếu đã có tài khoản, xem lại email cấp thông tin hoặc liên hệ VNPay. Không ghi Hash Secret vào mã nguồn, Git, ứng dụng hoặc chat.
3. Trong Supabase Dashboard → Edge Functions → Secrets, tạo `VNPAY_TMN_CODE` và `VNPAY_HASH_SECRET` với giá trị tương ứng. Đảm bảo dùng thông tin **Sandbox**, không dùng thông tin production.
4. Cấu hình IPN URL Sandbox tại phía VNPay là `https://orjrelpvyicjagopsylf.supabase.co/functions/v1/vnpay-ipn` bằng phương thức GET. Nếu merchant không tự sửa được, liên hệ hỗ trợ VNPay để cập nhật. Return URL được máy chủ tự đưa vào yêu cầu là `https://orjrelpvyicjagopsylf.supabase.co/functions/v1/vnpay-return`.

Thông số tích hợp và thẻ test xem trong [tài liệu VNPay](https://sandbox.vnpayment.vn/apis/docs/gioi-thieu/). Cổng Sandbox chỉ chấp nhận thẻ thử nghiệm VNPay cung cấp.

## Luồng hoạt động

- Người dùng chọn **Thanh toán VNPay Sandbox**. Máy chủ kiểm tra sự kiện, giá và tồn kho; giữ chỗ trong 15 phút, chưa tạo vé.
- `vnpay-create` tạo URL tại đúng host Sandbox. Return URL chuyển hướng tới trang HTML của Cloudflare Worker (không chuyển tiếp tham số thanh toán): trên web có nút đóng tab thanh toán; trên Android có liên kết mở ví vé trong ứng dụng (cần cài bản Android có hỗ trợ liên kết này). Nếu trình duyệt không cho đóng tab hoặc mở ứng dụng, người dùng chuyển về EventHub thủ công. Return URL không tự xác nhận giao dịch.
- `vnpay-ipn` kiểm tra chữ ký và dữ liệu, rồi gọi RPC bằng quyền máy chủ. RPC so khớp số tiền, xử lý callback lặp và chỉ tạo booking/vé sau thông báo hợp lệ có trạng thái thành công.
- Trong ví vé hoặc màn hình thanh toán, người mua có thể mở **Giao dịch VNPay đang chờ** và xác nhận hủy giao dịch không còn thanh toán; việc hủy giải phóng chỗ giữ. Không hủy khi còn thực hiện thanh toán tại VNPay. `pg_cron` cũng chạy mỗi phút để giải phóng chỗ hết hạn. Nếu thông báo thành công đến sau khi chỗ đã được giải phóng, trạng thái là `needs_review`, không tự cấp vé. Cần kiểm tra và xử lý thủ công.
- Nút **Xác nhận đặt vé mô phỏng** cũ vẫn tồn tại tách biệt và có thể tạo đơn mô phỏng không qua VNPay. Vì thế bản này không thể coi là cơ chế bắt buộc thanh toán hay dùng cho giao dịch thật.

Không tự ý chạy `supabase db push` hàng loạt: migration đồng bộ theo sự kiện trước đây vẫn đang được hoãn và lịch sử migration cũ cần được đối chiếu.

## Kết quả kiểm tra 23/12/2026

- 98 kiểm thử Flutter và 6 bài kiểm thử Node liên quan VNPay đạt; phân tích Flutter không báo lỗi.
- PostgreSQL thử nghiệm đã kiểm tra giữ chỗ, không tạo vé sớm, quyền, giá, số tiền, callback lặp, thất bại, hết hạn và callback muộn. Hai yêu cầu đồng thời tranh một chỗ: một thành công, một nhận hết vé.
- Đã triển khai bảng/RPC và ba Edge Function Sandbox lên Supabase. Cron đã chạy và giải phóng một giữ chỗ QA hết hạn; IPN thiếu/sai chữ ký bị từ chối, endpoint tạo giao dịch từ chối yêu cầu thiếu đăng nhập.
- Web và Android máy ảo đã mở được màn hình chờ từ sự kiện QA. URL Sandbox được tạo thành công, nhưng cổng VNPay trả `Website này chưa được phê duyệt` ngay cả sau khi chủ dự án xác nhận website đã được duyệt. Chưa có giao dịch thành công và chưa kiểm tra được IPN thật đầu cuối. Trang lỗi VNPay trả mã `71`; mã tra cứu quan sát tại lần thử lại là `oloXJxfHnM`. Cần VNPay kiểm tra terminal/TMN Code và cấu hình Sandbox/URL tương ứng.
- Sự kiện `QA VNPAY Sandbox Test` được xuất bản để kiểm thử. Các giữ chỗ QA không hoàn tất sẽ hết hạn.

## Kiểm tra lại sau khi lưu IPN

- Giao dịch QA mới gửi đúng terminal `JQ55TVNT`, API `2.1.0` và host Sandbox; VNPay vẫn hiển thị `Website này chưa được phê duyệt`, mã kỹ thuật `71`, mã tra cứu `S1DYqCu9xM` lúc 20:57:57 ngày 23/12/2026. Việc lưu IPN chưa thể được xác nhận qua IPN thật vì cổng chưa cho thực hiện thanh toán.
- Đã thử RPC hủy bằng đúng tài khoản với giao dịch QA; giao dịch chuyển `expired`. Giao diện quản lý chờ được kiểm tra trên web; không hủy các giao dịch khác của người dùng. Tài khoản có thể có các giao dịch khác tự hết hạn theo lịch của chúng.
- Sau khi thêm quản lý/hủy giao dịch chờ, 99 kiểm thử Flutter thành công, web release và Android debug build thành công. Máy ảo không phản hồi khi cài bản Android mới nên chưa xác nhận giao diện thay đổi trên thiết bị.

## Kiểm tra lại terminal cũ

- Sau khi người dùng khôi phục cấu hình cũ, một yêu cầu QA mới đã dùng đúng terminal `JQ55TVNT`, endpoint Sandbox, phiên bản `2.1.0`, tổng 10.000 VND (tham số `vnp_Amount=1000000`) và địa chỉ return của dự án. VNPay hiển thị `Website này chưa được phê duyệt`, mã tra cứu `QdhxHjMBfP` lúc 21:30:37 ngày 23/12/2026. Đã hủy riêng giữ chỗ QA sau kiểm tra.
- Sáu kiểm thử Node với dữ liệu giả lập đạt; kết quả đó không xác nhận Hash Secret thực tế khớp với VNPay hay terminal đã được kích hoạt.
- Nhờ VNPay kiểm tra trạng thái terminal, môi trường Sandbox và domain/URL đăng ký cho mã `JQ55TVNT`; không gửi Hash Secret qua chat. IPN chỉ được kiểm tra đầu cuối sau khi thực hiện được giao dịch Sandbox.
