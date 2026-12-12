# Đi chợ tiện lợi

Ứng dụng IT4788 giúp các thành viên gia đình chia nhau đi chợ, quản lý thực phẩm trong tủ lạnh và lên thực đơn. Nhánh `dicho` chứa ứng dụng Flutter và API Node.js viết lại từ đầu. API lưu dữ liệu vào SQLite trên máy chạy server.

## Chạy trên máy

Dùng Flutter 3.47 với Dart 3.13.7 trở lên và Node.js 24 LTS. Mở hai terminal từ thư mục chứa README này.

**Terminal 1** chạy API.

```powershell
cd server
npm ci
npm start
```

**Terminal 2** chạy ứng dụng web.

```powershell
flutter pub get
flutter run -d edge
```

Trên máy có Chrome, dùng `flutter run -d chrome`. API mặc định chạy tại `http://127.0.0.1:3000/it4788/`. Dữ liệu được tạo trong `server/data/dicho.sqlite` ở lần chạy đầu. Có thể kiểm tra máy chủ bằng cách mở `/it4788/health`.

### Dùng thử lần đầu

1. Chọn **Đăng ký**, nhập họ tên, tên đăng nhập, email và mật khẩu. Trong chế độ phát triển trên máy cá nhân, màn hình xác minh hiển thị mã dùng thử. Nhập mã rồi đăng nhập.
2. Vào **Gia đình & tài khoản** và chọn **Tạo nhóm gia đình**. Để chia sẻ, thêm tên đăng nhập của người thân đã đăng ký và xác minh. Người vừa được thêm có thể dùng nút cập nhật để thấy nhóm.
3. Vào **Tủ lạnh → Thực phẩm** để tạo nguyên liệu, chọn danh mục và đơn vị. Dùng nguyên liệu đó khi thêm món cần mua, nhập tủ lạnh, lưu công thức hoặc lập thực đơn.
4. Đánh dấu món đã mua trong danh sách đi chợ. Khi dùng thực phẩm trong tủ lạnh, ghi nhận số lượng đã dùng. **Báo cáo** tổng hợp hai loại hoạt động trong khoảng ngày đã chọn.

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

Kiểm thử backend tự tạo dữ liệu riêng, chạy API HTTP trên cổng tạm và mở lại tệp SQLite để kiểm tra lưu trữ. Kiểm thử nhắc hạn dùng sử dụng bộ gửi thay thế để kiểm tra thử lại và chống gửi trùng.

## Bố cục mã nguồn

| Thư mục | Nội dung |
| --- | --- |
| `lib/` | Khởi động ứng dụng, phiên đăng nhập, tổng quan, gia đình, quản trị và nhận thông báo |
| `lib/features/` | Đi chợ, tủ lạnh, danh mục thực phẩm, thực đơn, công thức và báo cáo |
| `server/src/` | HTTP API `/it4788/`, đăng nhập, quản trị, dữ liệu SQLite và tác vụ nhắc hạn |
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
