# Đi chợ thông minh (Smart Grocery)

Frontend Flutter/Dart cho đồ án IT4788. Ứng dụng dùng Provider, Dio và
`flutter_secure_storage`; access token được lưu cục bộ an toàn và tự gắn vào
header `Authorization: Bearer ...` cho các request cần đăng nhập.

## Cấu trúc repo

| Thư mục | Nội dung |
| --- | --- |
| `/` (gốc) | App Flutter (Provider, Dio, `flutter_secure_storage`) |
| [`server/`](server/README.md) | Backend Node.js 22 + Express 5 + PostgreSQL, mọi API dưới `/it4788`. Danh sách API và bảng mã: [`server/docs/api.md`](server/docs/api.md) |
| `docs/` | Tài liệu, wireframe của nhóm |

Có thể dùng **Xem thử không cần đăng nhập** trong app để xem các màn hình bằng dữ liệu mẫu mà không cần backend.

## Chạy local

Chạy cả backend lẫn app trên một máy, không cần Supabase hay Firebase: dữ liệu nằm trong Postgres trên máy, đăng nhập
dùng `AUTH_DRIVER=local`, ảnh lưu vào thư mục `uploads/`, thông báo chỉ in ra log. Lệnh dưới đây chạy được trên
Windows (PowerShell), macOS và Linux; chỗ nào khác nhau có ghi rõ.

### 1. Cài công cụ

| Công cụ | Bản | Ghi chú |
| --- | --- | --- |
| Git | bất kỳ | |
| Node.js | 22 | <https://nodejs.org> (bản LTS 22) hoặc `nvm install 22`. Kiểm tra: `node -v` ra `v22...` |
| PostgreSQL | 16 (14 trở lên đều được) | Chọn **một** trong hai: cài bản Windows/macOS từ <https://www.postgresql.org/download/> (nhớ mật khẩu user `postgres`), hoặc chạy bằng Docker Desktop (bước 3) |
| Flutter | 3.19 trở lên | Chỉ cần khi chạy app. `flutter doctor` để kiểm tra |

### 2. Lấy code và cài thư viện backend

```bash
git clone -b be-long https://gitlab.nqtuan0192.me/nhom-4/da-nen-tang.git
cd da-nen-tang/server
npm install
```

### 3. Tạo database

Cách A, dùng Docker (không phải cài Postgres):

```bash
docker compose --profile local up -d db     # Postgres 16, user postgres / mật khẩu postgres, đã có sẵn DB "dicho"
```

Cách B, Postgres cài trên máy: tạo DB tên `dicho` bằng pgAdmin, hoặc

```bash
psql -U postgres -c "CREATE DATABASE dicho"
```

### 4. Tạo file `.env`

```bash
cp .env.example .env          # Windows PowerShell: Copy-Item .env.example .env
```

Mở `.env`, điền đúng một dòng (đổi `postgres:postgres` thành `postgres:<mật khẩu của bạn>` nếu dùng cách B):

```bash
DATABASE_URL=postgresql://postgres:postgres@localhost:5432/dicho
```

Các dòng khác để nguyên. Không commit file `.env`.

### 5. Tạo bảng, dữ liệu mẫu và chạy server

```bash
npm run db:setup     # tạo bảng + danh mục thực phẩm, đơn vị, công thức + 3 tài khoản demo
npm run dev          # chạy server, tự reload khi sửa code
```

Thấy `API chạy tại http://localhost:3000/it4788` là xong. Kiểm tra:

- <http://localhost:3000/it4788/health> trả `{"code":"00000",...}`.
- <http://localhost:3000/it4788/docs>: Swagger UI, gọi thử mọi API. Chạy `#1 Đăng nhập` với tài khoản demo, copy
  `accessToken` vào nút **Authorize**.
- Postman: import `server/docs/postman_collection.json`, chạy `#1 Đăng nhập` trước, token tự lưu.

Tài khoản demo (mật khẩu `123456`):

| Email | Vai trò |
| --- | --- |
| `demo@dicho.local` | Trưởng nhóm "Gia đình Demo", đã có đồ trong tủ lạnh, danh sách đi chợ, bữa ăn |
| `minh@dicho.local` | Thành viên cùng nhóm |
| `admin@dicho.local` | Quản trị viên (API `admin/`) |

Đăng ký tài khoản mới: mã xác minh 6 số được in ra cửa sổ chạy server (`[auth:local] Mã xác minh cho ...`), không gửi
mail. Muốn bỏ bước xác minh thì đặt `LOCAL_AUTO_CONFIRM=true` trong `.env`.

### 6. Chạy app Flutter

Mở terminal thứ hai ở thư mục gốc của repo (`da-nen-tang/`, chứa `pubspec.yaml`), để server ở bước 5 vẫn chạy:

```bash
flutter pub get
```

Repo chưa có thư mục `android/`, `ios/`. Lần đầu chạy trên Android thì tạo bằng
`flutter create --project-name smart_grocery --platforms android .` (chỉ thêm file mới, không đụng code trong `lib/`).

| Chạy trên | Lệnh | App gọi tới |
| --- | --- | --- |
| Chrome / Edge | `flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3000/it4788` | máy đang chạy |
| Android Emulator | `flutter run` | `http://10.0.2.2:3000/it4788` (mặc định, 10.0.2.2 là máy chủ của emulator) |
| Điện thoại thật (cùng Wi-Fi) | `flutter run --dart-define=API_BASE_URL=http://<IP máy tính>:3000/it4788` | IP LAN của máy chạy server (`ipconfig` / `ifconfig`) |

Đăng nhập bằng `demo@dicho.local` / `123456`.

### Lỗi hay gặp

| Hiện tượng | Cách sửa |
| --- | --- |
| `Thiếu DATABASE_URL` khi chạy server | Chưa có file `.env` hoặc chưa điền `DATABASE_URL` (bước 4) |
| `password authentication failed for user "postgres"` | Mật khẩu trong `DATABASE_URL` sai |
| `database "dicho" does not exist` | Chưa tạo DB (bước 3) |
| `ECONNREFUSED 127.0.0.1:5432` | Postgres chưa chạy: mở service PostgreSQL, hoặc `docker compose --profile local up -d db` |
| `EADDRINUSE :3000` | Cổng 3000 đang bị dùng: đặt `PORT=3001` trong `.env` (và đổi URL của app theo) |
| App báo "Không thể kết nối máy chủ" | Server chưa chạy, hoặc sai `API_BASE_URL` (emulator phải dùng `10.0.2.2`, điện thoại phải dùng IP LAN và tường lửa Windows cho phép Node.js) |
| Android chặn HTTP (cleartext) | Thêm `android:usesCleartextTraffic="true"` vào thẻ `<application>` trong `android/app/src/main/AndroidManifest.xml` |
| Muốn làm lại dữ liệu từ đầu | Xóa và tạo lại DB `dicho`, rồi `npm run db:setup` |

### Lệnh khác

| Lệnh | Việc |
| --- | --- |
| `npm run dev` | Chạy server, tự reload |
| `npm start` | Chạy server không reload |
| `npm run db:migrate` | Áp migration mới (`npm run db:migrate -- --status` để xem) |
| `npm run db:seed` | Seed danh mục chung (`-- --demo` thêm tài khoản demo) |
| `npm test` | Test (vitest + supertest). Có `TEST_DATABASE_URL` thì chạy cả test tích hợp trên Postgres thật |
| `npm run lint` | ESLint |
| `npm run docs:export` | Ghi lại `docs/openapi.json` + `docs/postman_collection.json` |

Chạy test tích hợp: tạo DB tên có chữ `test` (script xóa sạch schema của DB đó), rồi đặt
`TEST_DATABASE_URL=postgresql://postgres:postgres@localhost:5432/dicho_test` và chạy `npm test`.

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

Các request đều xử lý envelope `{ "code", "message", "data" }`. Mỗi API có mã thành công riêng theo tài liệu
môn học (vd. `00047` đăng nhập, `00287` thêm task), nên app coi HTTP 2xx là thành công. `00006`/`00011`/`00012`
(thiếu token, token hết hạn, token sai) là phiên không hợp lệ; các mã lỗi khác hiển thị message của server.

## Endpoint cần backend xác nhận/triển khai

Backend (thư mục `server/`) đã nhận các key dưới đây như bí danh của tên trường trong tài liệu API; danh sách đầy đủ ở
[`server/docs/api.md`](server/docs/api.md).

Đề bài chỉ cung cấp payload chi tiết cho `POST /shopping/task/`. Các payload
đăng nhập, thêm thực phẩm, tạo danh sách, cập nhật bữa ăn và xóa công thức hiện
dùng các key phổ biến như `email`, `password`, `foodId`, `foodName`, `quantity`,
`unit`, `expiryDate`, `storageLocation`, `name`, `assignedTo`, `mealName`,
`date`, `mealType` và `recipeId`. Các màn hình tải dữ liệu dùng thêm `GET /fridge/`,
`GET /shopping/`, `GET /meal/`, `GET /recipe/` để hiển thị danh sách; cần xác
nhận các route và tên field với backend trước khi tích hợp cuối.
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
