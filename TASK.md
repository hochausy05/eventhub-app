# EventHub — Task Checklist

Checkboxes reflect **verified implementation**, not intentions. Execute one assigned ID at a time.

## Phase A — Demo v0.1 (lecturer preview)

- [x] **DEMO-01** — Flutter bootstrap, three placeholder tabs, routing, tests, README.
- [x] **DEMO-02** — Indigo visual direction; theme, typography, reusable UI components, and navigation styling.
- [x] **DEMO-03** — Add 8 fictional sample events, validated ticket types, and a replaceable mock repository.
- [x] **DEMO-04** — Discovery list, basic search/filter, event details, and navigation.
- [x] **DEMO-05** — Simulated one-type booking (1–4 tickets), ticket wallet, and QR preview.
- [x] **DEMO-06** — Demo role switch, organizer event list, create/edit form, sample metrics.
- [x] **DEMO-07** — UI polish, empty/error states, responsiveness, and flow review.
- [x] **DEMO-08** — Analyze/test, Android APK, documentation, and 3–4-minute demo script.

**Optional only if time remains:** scanner screen preview. Do not claim it performs authenticated check-in.

## Web companion

- [x] **ADMIN-01** — Local Flutter web admin panel, event publishing, sales dashboard, organizers and browser order lookup.

## Shared Android and web data

- [x] **SYNC-01** — Connect Android and web to the hosted EventHub project, sync events and simulated orders, verify database access and release builds. Admin assignment deferred by owner. See [setup and review](docs/supabase.md).

## Phase B — Full implementation (after lecturer feedback)

- [ ] **FULL-01** — Record lecturer feedback and freeze the revised scope.
- [ ] **FULL-02** — Supabase schema, Auth, profile roles, RLS, and migrations.
- [ ] **FULL-03** — Persistent event/ticket-type management and discovery.
- [ ] **FULL-04** — Transactional booking, inventory protection, and booking history.
- [ ] **FULL-05** — Secure QR issuance, wallet retrieval, online scanner/check-in, duplicate protection. Demo online scanner and duplicate protection are implemented; production QR security and physical-device validation remain open.
- [ ] **FULL-06** — Gemini recommendations grounded in published events; streaming if required.
- [ ] **FULL-07** — Organizer statistics, end-to-end tests, security review, release, and report.



## AI, offline và release (2026-12-22)

- [x] Gợi ý Gemini qua máy chủ và kiểm tra bằng khóa thật.
- [x] Cache sự kiện, vé và check-in trên Android; lưu chỉnh sửa bản nháp và phát hiện xung đột bằng phiên bản.
- [x] Đo coverage các tệp có trong LCOV (81,22%) và thử tự động.
- [x] Đo độ trễ AI, bộ nhớ và khung hình trên máy ảo Android profile.
- [x] Tạo keystore riêng và xác minh chữ ký APK release.
- [ ] Thử toàn bộ đồng bộ bản nháp và bản release trên thiết bị Android thật; thử iOS và offline web.

Chi tiết và giới hạn: `docs/offline-ai-release.md`.

## VNPay Sandbox (23/12/2026)

- [x] Giao diện tạo giao dịch và theo dõi trạng thái VNPay Sandbox trên web/Android.
- [x] Giữ chỗ tạm, xác minh IPN, chống xử lý lặp và giải phóng giữ chỗ hết hạn; đã triển khai Supabase và kiểm thử độc lập.
- [ ] Giao dịch VNPay Sandbox thành công và IPN thật đầu cuối: cổng đang báo website chưa được phê duyệt; cần VNPay xác minh.
- [ ] Chính sách bắt buộc thanh toán, đối soát/hoàn tiền và sử dụng thực tế: không thuộc bản Sandbox này.

Chi tiết: `docs/vnpay-sandbox.md`.

- [x] Cho phép người mua xem và hủy giao dịch VNPay đang chờ; đã kiểm thử RPC trên Supabase và giao diện web.
- [ ] Kiểm thử bản Android có nút quản lý giao dịch chờ trên thiết bị và giao dịch thành công với IPN thật.
