# Đi chợ tiện lợi

Ứng dụng IT4788 giúp các thành viên gia đình chia nhau đi chợ, quản lý thực phẩm trong tủ lạnh và lên thực đơn. Nhánh `dicho` chứa ứng dụng Flutter và API Node.js. API kết nối PostgreSQL qua `DATABASE_URL`.

## Chạy trên máy

Dùng Flutter 3.47 với Dart 3.13.7 trở lên và Node.js 24 LTS. Mở hai terminal từ thư mục chứa README này.

**Terminal 1** chạy API.

```powershell
cd server
npm ci
Copy-Item .env.example .env
docker compose up -d --wait
npm run db:migrate
npm start
```

**Terminal 2** chạy ứng dụng web.

```powershell
flutter pub get
flutter run -d edge
```

Trên máy có Chrome, dùng `flutter run -d chrome`. API mặc định chạy tại `http://127.0.0.1:3000/it4788/`. PostgreSQL local chạy trong Docker ở cổng `55432`, dữ liệu lưu trong volume `postgres_data`. Endpoint `/it4788/health` kiểm tra kết nối database. Sao chép `.env.example` khi cấu hình lần đầu. Máy hiện tại đã có `.env` và database demo.

### Chuyển dữ liệu từ bản cũ

Trong thư mục `server`, chạy lệnh sau với PostgreSQL mới chưa có tài khoản.

```powershell
npm run db:import-sqlite -- data/dicho.sqlite
```

Script đọc tệp nguồn, nhập các bảng trong một transaction, đối chiếu số bản ghi và cập nhật bộ đếm ID. Nó từ chối database đích đã có tài khoản. Bản dữ liệu trên máy này đã chuyển sang PostgreSQL, gồm cả tài khoản, mật khẩu đã băm, phiên đăng nhập và bộ thực phẩm demo. Tệp nguồn được giữ lại để đối chiếu.

### Deploy backend

Chọn dịch vụ PostgreSQL, tạo database riêng và đặt `DATABASE_URL` bằng chuỗi kết nối do dịch vụ cung cấp. Giữ các tham số SSL và chứng chỉ theo cấu hình của nhà cung cấp. Tài khoản database cần quyền tạo bảng và dùng extension `citext`.

Trong môi trường deploy, đặt `NODE_ENV=production`, `HOST=0.0.0.0`, `PORT` theo nền tảng, `CORS_ORIGINS` bằng origin của frontend và cấu hình SMTP như hướng dẫn bên dưới. Chạy `npm ci --omit=dev`, `npm run db:migrate`, rồi `npm start`. Có thể build bằng `server/Dockerfile` với build context là `server`. Dữ liệu PostgreSQL được lưu trên dịch vụ database riêng.

Truy vấn sử dụng connection pool. Mỗi transaction dùng cùng một connection và khóa ghi để bảo vệ các thao tác kiểm tra rồi cập nhật khi có nhiều yêu cầu đồng thời. [Tài liệu transaction của node-postgres](https://node-postgres.com/features/transactions)

### Dùng thử lần đầu

1. Chọn **Đăng ký**, nhập họ tên, tên đăng nhập, email và mật khẩu. Trong chế độ phát triển trên máy cá nhân, màn hình xác minh hiển thị mã dùng thử. Nhập mã rồi đăng nhập.
2. Vào **Gia đình & tài khoản** và chọn **Tạo nhóm gia đình**. Để chia sẻ, thêm tên đăng nhập của người thân đã đăng ký và xác minh. Người vừa được thêm có thể dùng nút cập nhật để thấy nhóm.
3. Vào **Tủ lạnh → Thực phẩm** để tạo nguyên liệu, chọn danh mục và đơn vị. Dùng nguyên liệu đó khi thêm món cần mua, nhập tủ lạnh, lưu công thức hoặc lập thực đơn.
4. Đánh dấu món đã mua trong danh sách đi chợ. Khi dùng thực phẩm trong tủ lạnh, ghi nhận số lượng đã dùng. **Báo cáo** tổng hợp hai loại hoạt động trong khoảng ngày đã chọn.

### Tài khoản demo có sẵn

Database demo hiện tại đã có sẵn một gia đình và dữ liệu mẫu. Có thể đăng nhập ngay bằng:

| Vai trò | Email | Tên đăng nhập | Mật khẩu |
| --- | --- | --- | --- |
| Trưởng nhóm/quản trị | `demo1212173932@example.test` | `demo1212173932` | `DichoDemo9` |
| Thành viên | `mem12121739@example.test` | `mem12121739` | `DichoMember9` |

Tài khoản trưởng nhóm có hơn 100 thực phẩm thuộc nhiều danh mục, danh sách đi chợ, dữ liệu tủ lạnh, công thức, lịch bữa ăn và báo cáo mẫu. Dùng cửa sổ ẩn danh hoặc đăng xuất trước khi chuyển sang tài khoản thành viên để kiểm tra phân quyền. Nếu database bị tạo lại từ đầu, các tài khoản này không tự xuất hiện; hãy chạy seed/import dữ liệu demo hoặc đăng ký lại theo phần **Dùng thử lần đầu**.

### Chạy trên điện thoại

Android Emulator kết nối tới `10.0.2.2:3000` theo mặc định. Với iOS Simulator, ứng dụng dùng `127.0.0.1:3000`. Chạy `flutter devices` rồi dùng `flutter run -d <device-id>`. Để build iOS cần macOS và Xcode.

Với điện thoại thật, chạy server trên cùng mạng và truyền địa chỉ API của máy tính. Ví dụ cho Android debug trong mạng phát triển riêng, đặt các biến sau ở terminal chạy server.

```powershell
$env:HOST = "0.0.0.0"
$env:LOCAL_VERIFICATION = "1"
npm start
```

Ở thư mục Flutter, thay địa chỉ mẫu bằng IP của máy tính và tên thiết bị bằng ID từ `flutter devices`.

```powershell
flutter run -d <device-id> --dart-define=API_BASE_URL=http://192.168.1.12:3000/it4788
```

Bản phát hành dùng API HTTPS. Khi phục vụ web từ domain riêng, đặt `CORS_ORIGINS` ở server và truyền `API_BASE_URL` khi build Flutter.

## Tài khoản quản trị và email

Đăng ký và xác minh tài khoản trước. Trong thư mục `server`, cấp quyền cho tài khoản đã chọn rồi mở lại ứng dụng.

```powershell
npm run admin -- tenban@example.com
```

Mục **Quản trị** cho phép khóa hoặc mở tài khoản, quản lý danh mục, đơn vị và xem nhật ký. Các API quản trị kiểm tra quyền trên máy chủ.

Để gửi mã xác minh qua email, sao chép `server/.env.example` thành `server/.env`, điền `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD`, `MAIL_FROM` và khởi động lại server. Khi triển khai, đặt `NODE_ENV=production`, cấu hình SMTP và dùng HTTPS.

## Nhắc hạn dùng

Mục **Hôm nay** lấy các thực phẩm từ hôm nay đến ba ngày tới. Để nhận thông báo trên Android hoặc iOS khi ứng dụng ở nền, cấu hình thêm Firebase Cloud Messaging cho app `vn.it4788.dicho`.

1. Đặt `google-services.json` vào `android/app/`. Với iOS, thêm `GoogleService-Info.plist` vào target Runner trong Xcode, bật Push Notifications và cấu hình khóa APNs trong Firebase.
2. Trên máy chủ, đặt `GOOGLE_APPLICATION_CREDENTIALS` trỏ tới tệp tài khoản dịch vụ của dự án Firebase rồi khởi động lại. Server kiểm tra khi khởi động và mỗi 15 phút. Mỗi thiết bị nhận một lần cho từng mục và ngày hết hạn.
3. Chạy ứng dụng di động với `--dart-define=ENABLE_PUSH=true` và bật **Thông báo thực phẩm sắp hết hạn** trong mục tài khoản.

Hướng dẫn cấu hình nền tảng và dịch vụ gửi tin có tại [Firebase cho Flutter](https://firebase.google.com/docs/cloud-messaging/flutter/get-started) và [FCM HTTP v1](https://firebase.google.com/docs/cloud-messaging/send/v1-api).

## Kiểm thử và build

```powershell
flutter analyze
flutter test
flutter build web
npm --prefix server test
```

Kiểm thử backend tạo schema PostgreSQL riêng cho từng kịch bản, chạy API HTTP trên cổng tạm rồi khởi động lại API để kiểm tra lưu trữ. Có thể đặt `TEST_DATABASE_URL` để dùng database kiểm thử riêng. Kiểm thử nhắc hạn dùng sử dụng bộ gửi thay thế để kiểm tra thử lại và chống gửi trùng.

## Bố cục mã nguồn

| Thư mục | Nội dung |
| --- | --- |
| `lib/` | Khởi động ứng dụng, phiên đăng nhập, tổng quan, gia đình, quản trị và nhận thông báo |
| `lib/features/` | Đi chợ, tủ lạnh, danh mục thực phẩm, thực đơn, công thức và báo cáo |
| `server/src/` | HTTP API `/it4788/`, đăng nhập, quản trị, PostgreSQL và tác vụ nhắc hạn |
| `server/src/grocery/` | Các nghiệp vụ mua sắm, lưu trữ thực phẩm và kế hoạch bữa ăn theo nhóm |
| `test/`, `server/test/` | Kiểm thử ứng dụng và API |

## Kiểm tra bản demo trên nhánh dicho

Đã thao tác giao diện web bằng Edge ở màn hình rộng 1160 px và điện thoại giả lập 360 px. Luồng kiểm tra gồm đăng ký, xác minh, tạo nhóm, tạo trứng, nhập 6 đơn vị vào tủ, dùng 2, xem tủ còn 4, xem báo cáo mua 6 và dùng 2, tạo công thức từ trứng và lập lịch bữa ăn. Hai tài khoản thử nghiệm được dùng để kiểm tra thêm thành viên và phân công danh sách.

Các trang nghiệp vụ có nút **Cập nhật dữ liệu** để lấy thay đổi do thành viên khác vừa thực hiện. Lựa chọn ngày nhập tủ mặc định là ba ngày tới và có thể sửa bằng bộ chọn ngày.

Bốn bài kiểm thử Flutter bao gồm phục hồi phiên, làm mới token đồng thời, xử lý dữ liệu phiên bị hỏng và nhập số lượng bằng dấu phẩy khi bàn phím mở ở chiều rộng 360 px. Sáu bài backend kiểm tra quyền nhóm, lưu dữ liệu qua lần khởi động lại, số liệu báo cáo và thử lại thông báo bằng bộ gửi mô phỏng.

Môi trường Windows hiện thiếu Android SDK và macOS/Xcode. Chưa chạy bản Android/iOS và chưa xác nhận gửi FCM tới điện thoại thật. Cần cấu hình Firebase và thiết bị phù hợp để hoàn tất kiểm tra đó.

Có thể xem bản web đã build bằng terminal thứ hai sau khi chạy API theo hướng dẫn ở trên.

```powershell
python -m http.server 8080 --bind 127.0.0.1 --directory build/web
```

Mở http://127.0.0.1:8080. Dùng `flutter build web --no-web-resources-cdn` để đóng gói tài nguyên renderer phục vụ cục bộ.
