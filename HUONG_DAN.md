# Hướng dẫn sửa Vietnam Explorer (10 mục)

## Bước 0 – Cài thư viện và quyền
1. Trong `pubspec.yaml` đã thêm: `image_picker`, `path_provider`, `speech_to_text`, `share_plus`. Chạy:
   ```
   flutter pub get
   ```
   (Nếu báo xung đột phiên bản: `flutter pub add image_picker path_provider speech_to_text share_plus`.)
2. `android/app/src/main/AndroidManifest.xml`: thêm quyền `RECORD_AUDIO` và intent `android.speech.RecognitionService` trong `<queries>`.
3. `ios/Runner/Info.plist`: thêm các mô tả quyền Vị trí, Camera, Thư viện ảnh, Micro, Nhận diện giọng nói.
4. **Chạy lại bằng `flutter run`** (không dùng hot reload) vì có thêm plugin native.

## File mới
| File | Vai trò |
|---|---|
| `lib/core/providers/user_profile.dart` | Nguồn duy nhất cho **tên + ảnh đại diện** (Profile, Passport, Discover cùng đọc) |
| `lib/core/providers/app_settings.dart` | **Dark mode, đơn vị tiền, thông báo**; lưu bằng SharedPreferences; hàm quy đổi VND↔USD |
| `lib/core/services/location_weather_service.dart` | Xin quyền vị trí, lấy toạ độ, tên nơi chốn (OpenStreetMap), thời tiết (Open-Meteo, không cần API key) |

## 1. Passport hiện tên theo Profile (không phải Gmail)
- **Nguyên nhân:** Passport đọc `user.displayName` của Firebase, mà Profile chưa từng ghi tên vào đó nên bị rơi về email.
- **Sửa:** `passport_screen.dart` đọc `context.watch<UserProfileController>().displayName`. `UserProfileController.setDisplayName()` lưu vào SharedPreferences và gọi `updateDisplayName` của Firebase.
- Ở Profile, tên được hiện lớn, email hiện nhỏ bên dưới.

## 2. Ảnh Passport + Discover đồng bộ với Profile
- Cả 3 màn hình dùng chung `UserProfileController.avatar` (một `ImageProvider`).
- `passport_screen.dart`: `_PassportView` nhận tham số `avatar`.
- `home_discover_screen.dart`: icon người ở header thay bằng `CircleAvatar(backgroundImage: profile.avatar)`.

## 3. Chọn ảnh từ máy / chụp trực tiếp
- `profile_screen.dart` → `_showAvatarPickerSheet`: có "Choose from gallery", "Take a photo" và các ảnh preset.
- Ảnh được copy vào thư mục dữ liệu của app (`getApplicationDocumentsDirectory`) và lưu đường dẫn, nên không mất khi xoá ảnh gốc.
- Ảnh từ máy chỉ lưu **trên thiết bị này** (chưa đưa lên Firebase Storage).

## 4. Đổi mật khẩu trong Personal Details
- Thêm nút **Change password** → `_ChangePasswordDialog` (cuối `profile_screen.dart`).
- Quy trình Firebase bắt buộc: `reauthenticateWithCredential` bằng mật khẩu cũ → `updatePassword`.
- Có kiểm tra: ≥ 6 ký tự, khác mật khẩu cũ, xác nhận khớp; báo lỗi sai mật khẩu / mất mạng / `requires-recent-login`.
- Chỉ dùng được với tài khoản đăng nhập bằng email + mật khẩu.

## 5. Dark Mode
- `main.dart`: `MaterialApp` có `themeMode`, `darkTheme: AppTheme.darkTheme`, lấy từ `AppSettings`.
- `app_theme.dart`: thêm `darkTheme` và extension `context.pageBg / surfaceBg / ink / inkMuted / hairline / brand` — màu tự đổi theo theme.
- Đã thay màu cố định (`Colors.white`, `0xFFF7F8FA`…) bằng các màu này ở Profile, Passport (+ 2 widget thẻ), Discover, Map, app bar, bottom nav.
- Quy tắc khi viết màn hình mới: **không** dùng `Colors.white` làm nền, dùng `context.surfaceBg`. Vì các màu này cần `context` nên không đặt trong widget `const`.
- Chưa làm: kiểu bản đồ tối của Google Maps (cần JSON map style), trang Login/Booking vẫn dùng màu riêng.

## 6. Đơn vị tiền tệ ảnh hưởng Add activity
- Settings → Currency (VND/USD). Database **luôn lưu VND**; chỉ hiển thị/nhập theo đơn vị đang chọn.
- `planner_screen.dart`: nhãn ô nhập đổi thành `Estimated cost (USD)`; nhập USD sẽ được đổi ra VND trước khi lưu; danh sách hoạt động hiển thị `settings.format(...)`.
- Tỷ giá cố định `AppSettings.vndPerUsd = 25000` — sửa số này khi cần (hoặc gọi API tỷ giá nếu muốn tự động).

## 7. Xin quyền vị trí + thời tiết ở Discover
- `home_discover_screen.dart` gọi `LocationWeatherService.load()` khi mở màn hình: hỏi quyền → lấy vị trí → tên thành phố + nhiệt độ + icon thời tiết.
- Từ chối quyền / tắt GPS: dòng vị trí đổi thành lời nhắc; chạm vào để thử lại hoặc mở Cài đặt.
- Cần có mạng; cần kiểm tra trên **máy thật** hoặc emulator đã đặt vị trí.

## 8. Voice search
- Nút micro trong ô tìm kiếm dùng `speech_to_text`; chữ nhận diện được đổ vào ô tìm kiếm và lọc ngay.
- Tìm kiếm đã **bỏ dấu tiếng Việt** (`_fold`) nên nói "Hạ Long" vẫn ra "Ha Long".
- Ngôn ngữ nhận diện theo ngôn ngữ của điện thoại.

## 9. Share ở Passport
- `_shareAchievement()` chụp thẻ passport (`RepaintBoundary` → PNG), kèm câu giới thiệu, mở khung chia sẻ của hệ điều hành (`share_plus`).

## 10. Planner tick hoàn thành → mở khoá Passport
- `travel_repository.dart` → `setActivityCompleted`: khi tick, trong cùng một transaction sẽ ghi vào bảng `visits`.
  - Hoạt động gắn **một địa điểm** → mở khoá địa điểm đó.
  - Hoạt động gắn **một destination** → mở khoá các địa điểm thuộc destination đó.
  - Hoạt động **không gắn gì** → không mở được; app nhắc người dùng gắn địa điểm.
- Bỏ tick **không** thu hồi con dấu. Muốn thu hồi, cần thêm cột `source` vào bảng `visits` (phải nâng version database).
- Passport tự cập nhật vì đã `watch<TravelData>()`.

## Ghi chú
- Chưa chạy `flutter analyze/build` (môi trường không có Flutter SDK); đã kiểm tra cú pháp bằng parser Dart. Nếu báo lỗi khi build, gửi lại nội dung lỗi để sửa tiếp.
- Thư mục `lib/features/passports/` là bản sao không còn dùng (`main.dart` import `passport/`); có thể xoá.
