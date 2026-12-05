# Đi chợ thông minh (Smart Grocery)

Frontend Flutter/Dart cho đồ án IT4788. Ứng dụng dùng Provider, Dio và
`flutter_secure_storage`; access token được lưu cục bộ an toàn và tự gắn vào
header `Authorization: Bearer ...` cho các request cần đăng nhập.

## Chạy ứng dụng

Ứng dụng yêu cầu backend để đăng nhập và tải dữ liệu. Để chạy trên Microsoft
Edge, cấu hình base URL của backend:

```bash
flutter pub get
flutter run -d edge --dart-define=API_BASE_URL=https://api.example.com
```

Mặc định dùng `http://10.0.2.2:8000` cho Android Emulator trỏ tới máy host. Trên
thiết bị thật hoặc iOS, thay `api.example.com` bằng URL máy chủ có thể truy cập,
ưu tiên HTTPS. Để tạo cấu hình native lần đầu, chạy
`flutter create --project-name smart_grocery --platforms android,ios .` rồi cài
Android SDK nếu phát triển trên Android.

## API hiện có

- `POST /user/login/`: input `email`, `password`; sau đó `GET /user/` trả hồ sơ
  và token access được lưu từ phản hồi đăng nhập.
- `GET /food/`: danh mục gồm thực phẩm, nhóm danh mục và đơn vị.
- `GET /fridge/`: danh sách; `POST /fridge/` nhận `foodId`, `foodName`,
  `quantity`, `unit`, `expiryDate`, `storageLocation`.
- `GET /shopping/`; `POST /shopping/` nhận `name`, `assignedTo` (có thể thêm
  `date`) và trả `listId` hoặc `id`; `POST /shopping/task/` nhận `listId` và
  mảng `tasks` gồm `foodName`, `quantity`.
- `GET /meal/`; `PUT /meal/` nhận `mealName`, `date`, `mealType`.
- `GET /recipe/`; `DELETE /recipe/` nhận `recipeId` trong request body.

Các API danh sách trả mảng trực tiếp hoặc object chứa danh sách trong `data`.
Các API thao tác trả envelope thành công; API tạo danh sách mua sắm cần trả ID
để client chọn danh sách vừa tạo.

Các request đều xử lý envelope `{ "code", "message", "data" }`; mã `00287` là
thành công. Mã `00279`, `00281` và `00284` được chuyển thành thông báo phù hợp
trên giao diện.

## Endpoint cần backend xác nhận/triển khai

Các hàm repository đã được chuẩn bị theo những route đề xuất dưới đây. Backend
cần xác nhận URL, phương thức và tên field/payload trước khi triển khai; các hàm
có `TODO(API)` đánh dấu phần contract chưa được cung cấp:

| Method | Route đề xuất | Input | Output client cần |
| --- | --- | --- | --- |
| `POST` | `/user/register/` | `name`, `email`, `password` | Envelope thành công |
| `POST` | `/user/verify-email/` | `email`, `code` | Envelope thành công |
| `POST` | `/user/verification/resend/` | `email` | Envelope thành công |
| `PUT` | `/user/` | `name`, tùy chọn `email`, `avatarUrl` | Envelope thành công |
| `PUT` | `/user/password/` | `currentPassword`, `newPassword` | Envelope thành công |
| `DELETE` | `/user/` | — | Envelope thành công |
| `GET` | `/group/` | — | Object nhóm hoặc trạng thái chưa có nhóm |
| `POST` | `/group/` | `name` | Envelope thành công |
| `GET` | `/group/members/` | — | Mảng `members` |
| `POST` | `/group/members/` | `username` | Envelope thành công |
| `DELETE` | `/group/members/{memberId}/` | — | Envelope thành công |
| `POST` | `/food/` | `name`, `categoryId`, `unitId` | Envelope thành công |
| `PUT` | `/food/{foodId}/` | `name`, `categoryId`, `unitId` | Envelope thành công |
| `DELETE` | `/food/{foodId}/` | — | Envelope thành công |
| `GET` | `/fridge/{fridgeId}/` | — | Chi tiết thực phẩm trong tủ |
| `GET` | `/fridge/{fridgeId}/history/` | — | Mảng `history` |
| `PUT` | `/fridge/{fridgeId}/` | `foodId`, `foodName`, `quantity`, `unit`, `expiryDate`, `storageLocation` | Envelope thành công |
| `DELETE` | `/fridge/{fridgeId}/` | — | Envelope thành công |
| `GET` | `/shopping/{listId}/` | — | Chi tiết danh sách và `tasks` |
| `DELETE` | `/shopping/{listId}/` | — | Envelope thành công |
| `PUT` | `/shopping/task/{taskId}/` | `completed` | Envelope thành công |
| `DELETE` | `/shopping/task/{taskId}/` | — | Envelope thành công |
| `PUT` | `/meal/{mealId}/` | `mealName`, `date`, `mealType` | Envelope thành công |
| `DELETE` | `/meal/{mealId}/` | — | Envelope thành công |
| `POST` | `/recipe/` | `name`, `description`, `duration`, `ingredients`, `instructions` | Envelope thành công |
| `PUT` | `/recipe/{recipeId}/` | `name`, `description`, `duration`, `ingredients`, `instructions` | Envelope thành công |
| `PUT` | `/recipe/{recipeId}/favorite/` | `favorite` | Envelope thành công |
| `GET` | `/recipe/suggestions/` | — | Mảng `suggestions` |
| `POST` | `/recipe/{recipeId}/meal/` | `date`, `mealType` | Envelope thành công |
| `POST` | `/shopping/{listId}/recipe-items/` | `recipeId` | Envelope thành công, thêm nguyên liệu thiếu |
| `GET` | `/statistics/` | Query: `period`, tùy chọn `startDate`, `endDate` | Object thống kê |
| `GET` | `/admin/users/` | — | Mảng `users` |
| `PUT` | `/admin/users/{userId}/status/` | `blocked` | Envelope thành công |
| `GET` | `/admin/categories/` | — | Mảng `categories` |
| `POST` | `/admin/categories/` | `name` | Envelope thành công |
| `PUT` | `/admin/categories/{categoryId}/` | `name` | Envelope thành công |
| `DELETE` | `/admin/categories/{categoryId}/` | — | Envelope thành công |
| `GET` | `/admin/units/` | — | Mảng `units` |
| `POST` | `/admin/units/` | `name` | Envelope thành công |
| `PUT` | `/admin/units/{unitId}/` | `name` | Envelope thành công |
| `DELETE` | `/admin/units/{unitId}/` | — | Envelope thành công |
| `GET` | `/admin/logs/` | — | Mảng `logs` |

Các hàm có `TODO(API)` hiện gửi request thật tới route đề xuất; nếu backend chưa
triển khai hoặc contract chưa khớp, lỗi sẽ được trả về thay vì dùng dữ liệu demo.

Các payload hiện dùng key tiếng Anh camelCase, bao gồm
`foodId`, `foodName`, `quantity`, `unit`, `expiryDate`, `storageLocation`,
`assignedTo`, `mealName`, `date`, `mealType`, `ingredients` và `instructions`.
Phản hồi danh sách có thể là mảng trực tiếp hoặc object chứa `items`, `results`,
`foods`, `lists`, `meals`, `recipes` tương ứng. Khi có API contract chính thức,
cập nhật mapping trong `lib/features/grocery/data/` và các payload trong
`grocery_repository.dart`.
