# Đi chợ thông minh (Smart Grocery)

Frontend Flutter/Dart cho đồ án IT4788. Ứng dụng dùng Provider, Dio và
`flutter_secure_storage`; access token được lưu cục bộ an toàn và tự gắn vào
header `Authorization: Bearer ...` cho các request cần đăng nhập.

## Chạy ứng dụng

Web preview đã được cấu hình. Có thể dùng **Xem thử không cần đăng nhập** hoặc
**Đăng ký** để khám phá các màn hình bằng dữ liệu mẫu mà không cần backend.
Đăng nhập thật cần backend đang chạy. Để chạy trên Microsoft Edge, thay base URL
bằng Nginx/VPS của nhóm:

```bash
flutter pub get
flutter run -d edge --dart-define=API_BASE_URL=https://api.example.com
```

Mặc định dùng `http://10.0.2.2:8000` cho Android Emulator trỏ tới máy host. Trên
thiết bị thật hoặc iOS, thay `api.example.com` bằng URL máy chủ có thể truy cập,
ưu tiên HTTPS. Để tạo cấu hình native lần đầu, chạy
`flutter create --project-name smart_grocery --platforms android,ios .` rồi cài
Android SDK nếu phát triển trên Android.

## API được gọi

- `POST /user/login/`, sau đó `GET /user/`
- `GET /food/` và `GET /fridge/`; thêm thực phẩm qua `POST /fridge/`
- `GET /shopping/`, tạo danh sách qua `POST /shopping/` và thêm món qua
  `POST /shopping/task/`
- `GET /meal/`, cập nhật qua `PUT /meal/`
- `GET /recipe/`, xóa qua `DELETE /recipe/`

Các request đều xử lý envelope `{ "code", "message", "data" }`; mã `00287` là
thành công. Mã `00279`, `00281` và `00284` được chuyển thành thông báo phù hợp
trên giao diện.

## Giả định payload cần đối chiếu với backend

Đề bài chỉ cung cấp payload chi tiết cho `POST /shopping/task/`. Các payload
đăng nhập, thêm thực phẩm, tạo danh sách, cập nhật bữa ăn và xóa công thức hiện
dùng các key phổ biến như `email`, `password`, `foodId`, `foodName`, `quantity`,
`unit`, `expiryDate`, `storageLocation`, `name`, `assignedTo`, `mealName`,
`date`, `mealType` và `recipeId`. Các màn hình tải dữ liệu dùng thêm `GET /fridge/`,
`GET /shopping/`, `GET /meal/`, `GET /recipe/` để hiển thị danh sách; cần xác
nhận các route và tên field với backend trước khi tích hợp cuối.

Phản hồi danh sách có thể là mảng trực tiếp hoặc object chứa `items`, `results`,
`foods`, `lists`, `meals`, `recipes` tương ứng. Khi nhận API contract chính
thức, cập nhật mapping trong `lib/features/grocery/data/` và các payload trong
`grocery_repository.dart`.
