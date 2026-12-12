# API và hướng mở rộng

## Trạng thái hiện tại

Các endpoint chính đang có dưới prefix `/it4788/`:

### Tài khoản và gia đình

- `POST user` — đăng ký tài khoản
- `POST user/login` — đăng nhập
- `POST user/logout` — đăng xuất
- `POST user/refresh-token` — làm mới phiên
- `POST user/verify-email` — xác minh email
- `POST user/send-verification-code` — gửi lại mã xác minh
- `GET user` — lấy hồ sơ hiện tại
- `PUT user` — cập nhật hồ sơ
- `POST user/change-password` — đổi mật khẩu
- `DELETE user` — xóa tài khoản
- `POST user/group` — tạo/tham gia gia đình
- `GET user/group` — lấy thông tin gia đình
- `POST user/group/add` — thêm thành viên
- `DELETE user/group` — rời gia đình

### Danh mục và thực phẩm

- `GET food` — danh sách thực phẩm, tìm kiếm/lọc
- `GET food/category` — danh mục thực phẩm
- `GET food/unit` — đơn vị tính
- `GET fridge` — danh sách tủ lạnh
- `POST fridge` — thêm thực phẩm vào tủ
- `PUT fridge` — sửa số lượng/hạn dùng
- `DELETE fridge` — xóa thực phẩm
- `POST fridge/consume` — ghi nhận đã sử dụng
- `GET notifications` — thông báo hạn dùng

### Đi chợ

- `GET shopping` — danh sách mua hàng
- `POST shopping` — tạo danh sách mua
- `DELETE shopping` — xóa danh sách
- `GET shopping/task` — nhiệm vụ mua hàng
- `POST shopping/task` — thêm/giao nhiệm vụ
- `DELETE shopping/task` — xóa nhiệm vụ

### Công thức và bữa ăn

- `GET recipe` — danh sách công thức
- `POST recipe` — tạo công thức
- `DELETE recipe` — xóa công thức
- `GET recipe/suggestions` — gợi ý món theo tủ lạnh
- `GET meal` — lịch bữa ăn
- `POST meal` — thêm món vào lịch
- `DELETE meal` — xóa món khỏi lịch

### Quản trị

- `GET/POST/PUT/DELETE admin/category` — quản lý danh mục
- `GET/POST/PUT/DELETE admin/unit` — quản lý đơn vị
- `GET admin/users` — danh sách người dùng
- `PUT admin/users` — khóa/mở khóa tài khoản
- `GET admin/logs` — nhật ký hệ thống

## Endpoint nên bổ sung

Đây là các phần còn thiếu hoặc nên tách riêng trước khi mở rộng sản phẩm:

1. `GET reports/overview`, `GET reports/shopping`, `GET reports/consumption` — báo cáo có bộ lọc ngày, nhóm thực phẩm và thành viên.
2. `PUT user/group/member/:id`, `DELETE user/group/member/:id` — trưởng nhóm đổi vai trò hoặc loại thành viên cụ thể.
3. `POST user/forgot-password`, `POST user/reset-password` — khôi phục mật khẩu.
4. `GET user/sessions`, `DELETE user/sessions/:id` — quản lý các thiết bị đã đăng nhập.
5. `PUT shopping/task/:id` — cập nhật trạng thái, số lượng và người được giao bằng resource ID rõ ràng.
6. `PUT recipe/:id`, `PUT meal/:id` — chỉnh sửa thay vì chỉ tạo/xóa.
7. `POST devices`, `DELETE devices/:id` — đăng ký/hủy thiết bị nhận push notification.
8. `POST uploads/presign` — upload ảnh món ăn/thực phẩm lên object storage.
9. `GET health/ready` và `GET health/live` — tách readiness khỏi liveness khi deploy.
10. `GET /openapi.json` — tài liệu API tự động cho frontend và kiểm thử.

## Hướng mở rộng đề xuất

### Giai đoạn 1 — ổn định production

- Chuẩn hóa URL dạng `/families/:familyId/...` hoặc giữ một chuẩn resource ID thống nhất.
- Thêm validation request bằng Zod/Joi và schema response.
- Thêm pagination, sort và filter cho food, recipe, shopping, reports.
- Thêm rate limit đăng nhập, reset mật khẩu và API công khai.
- Thêm migration có phiên bản, backup PostgreSQL, logging và error tracking.

### Giai đoạn 2 — trải nghiệm người dùng

- Push notification trước hạn dùng và khi được giao nhiệm vụ.
- Upload ảnh công thức/thực phẩm.
- Chia sẻ công thức, yêu thích và đánh giá món ăn.
- Lặp lịch bữa ăn theo tuần.
- Import thực phẩm bằng barcode hoặc OCR hóa đơn.

### Giai đoạn 3 — quy mô lớn

- Redis cho cache/session và khóa phân tán.
- Worker queue cho email, push và báo cáo nặng.
- Object storage cho ảnh, CDN cho frontend.
- Read replica PostgreSQL nếu lượng đọc tăng mạnh.
- CI/CD, staging environment, monitoring và autoscaling.

## Kết luận

API hiện tại đủ cho luồng demo chính. Các ưu tiên tiếp theo là báo cáo tách riêng, khôi phục mật khẩu, quản lý thiết bị/push, chỉnh sửa resource bằng ID, upload ảnh và tài liệu OpenAPI. Không cần đổi toàn bộ stack; nên chuẩn hóa backend và bổ sung các lớp vận hành trước khi tăng quy mô.
