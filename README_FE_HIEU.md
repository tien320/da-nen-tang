# Ghi chú FE: màn hình và merge

Tài liệu này mô tả phần giao diện Flutter được bổ sung theo checklist FE. Phạm vi là đủ màn hình, điều hướng, thành phần và trạng thái nhìn thấy được; việc nối API và merge với BE để xử lý riêng.

## Giao diện đã bổ sung

- Điều hướng chính có **Tủ lạnh**, **Đi chợ**, **Bữa ăn**, **Công thức**, **Thêm**. Menu **Thêm** mở Thực phẩm, Gợi ý món, Thống kê, Nhóm gia đình, Tài khoản; Quản trị chỉ hiện cho admin.
- Đăng nhập, đăng ký, xác minh email; màn xác minh có nhập mã và gửi lại mã.
- Tủ lạnh có tìm kiếm, lọc danh mục, sắp xếp theo hạn dùng, màu trạng thái hạn dùng, chi tiết, lịch sử mẫu, ghi chú, vị trí lưu trữ và form thêm/sửa.
- Danh sách mua sắm có ngày, người phụ trách, số món đã mua; form tạo danh sách, thêm món, đánh dấu đã mua và xác nhận xóa.
- Bữa ăn có chế độ ngày/tuần, các buổi sáng/trưa/tối, form chọn món/buổi/ngày, sửa và xóa theo quyền trưởng nhóm.
- Công thức có tìm kiếm, yêu thích, danh sách/chi tiết, form thêm/sửa với nhiều nguyên liệu, số lượng, đơn vị và cách làm; có chọn ngày/buổi để thêm vào lịch.
- Thực phẩm có tìm kiếm, chip danh mục, ảnh giữ chỗ, form thêm/sửa và xác nhận xóa.
- Gợi ý món, Thống kê, Nhóm gia đình, Tài khoản, Quản trị, hộp thông báo và các màn trạng thái tải/rỗng/lỗi/mất mạng/chưa vào nhóm.
- Hộp thoại xác nhận được dùng cho các thao tác xóa có trong UI.

## Dữ liệu mẫu và giới hạn hiện tại

- Hình trong các danh sách đang là biểu tượng/ảnh giữ chỗ; chưa có bộ ảnh món ăn.
- Gợi ý, biểu đồ thống kê, lịch sử tủ lạnh và nhật ký quản trị dùng nội dung mẫu.
- Một số thao tác chỉnh sửa cục bộ chỉ đổi giao diện hiện tại. Nối API, xử lý ảnh thật, đồng bộ dữ liệu và xác nhận hợp đồng endpoint thuộc bước tích hợp sau.
- Chưa chạy walkthrough theo checklist; người phụ trách test FE cần đăng nhập bằng tài khoản trưởng nhóm, thành viên và admin để kiểm tra các quyền hiển thị.

## File liên quan khi tích hợp

### Flutter UI

- `lib/app/theme/app_theme.dart`
- `lib/features/auth/auth_screen.dart`
- `lib/features/auth/state/auth_provider.dart`
- `lib/features/home/app_shell.dart`
- `lib/features/fridge/fridge_screen.dart`
- `lib/features/shopping/shopping_screen.dart`
- `lib/features/meals/meals_screen.dart`
- `lib/features/recipes/recipes_screen.dart`
- `lib/features/more/more_screens.dart`
- `lib/features/grocery/data/grocery_models.dart`

### Cần đối chiếu riêng với BE

- `lib/features/grocery/data/grocery_repository.dart`
- `lib/features/grocery/state/grocery_provider.dart`
- `lib/features/group/data/group_repository.dart`
- `lib/features/admin/data/admin_repository.dart`
- `lib/features/auth/data/auth_repository.dart`

Các file trong nhóm này đang có thay đổi repository/provider liên quan đến dữ liệu và endpoint. Khi merge, đối chiếu diff hiện tại với nhánh BE và thống nhất request/response trước khi thay dữ liệu mẫu bằng dữ liệu thật.

## Lưu ý merge trong workspace hiện tại

- `README.md` đang ở trạng thái conflict (`UU`). File này được giữ nguyên; ghi chú FE nằm riêng trong `README_FE.md`.
- Có cả thay đổi staged lẫn unstaged và một số file mới/xóa sẵn trong workspace. Không dùng `git add -A` hoặc ghi đè toàn bộ file khi merge; xem riêng `git diff`, `git diff --cached` và `git status`.
- Merge các màn Flutter trước, sau đó đối chiếu model/provider/repository với BE. Giữ lại cả hai bên khi chúng có thay đổi độc lập.
- Sau khi tích hợp API và xử lý conflict, chạy lại analyzer/build và walkthrough checklist bằng từng vai trò.
