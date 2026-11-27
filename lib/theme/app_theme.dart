import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme
//tạo lớp chứa giao diện dùng chung
{
  static const Color primaryColor = Color(0xFF0F4C3A);
  static const Color secondaryColor = Color(0xFFF2B705);
  static const Color backgroundColor = Color(0xFFF7F8FA);

  static ThemeData get lightTheme
  //get lightTheme là getter,truy cập bằng AppTheme.lightTheme, trả về một cấu hình ThemeData
  //Getter này tạo cấu hình khi được gọi, không phải tự động lưu sẵn một đôí tượng duy nhất
  {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: backgroundColor, //đặt nền mặc định cho scaffold

      colorScheme: ColorScheme.fromSeed
        //formSeed tạo màu từ bản gốc
        (
        seedColor: primaryColor,
        primary: primaryColor,
        secondary: secondaryColor,
        surface: Colors.white,
      ),

      textTheme: GoogleFonts.beVietnamProTextTheme().copyWith
        //tạo chữ bằng phông Be VietNam Pro, sau đó tùy chỉnh 1 số kiểu chữ = copyWith
        (
        headlineLarge: GoogleFonts.beVietnamPro(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: primaryColor,
        ),
        headlineMedium: GoogleFonts.beVietnamPro(
          fontSize: 22,
          fontWeight: FontWeight.w700, //độ đậm
          color: primaryColor,
        ),
        titleLarge: GoogleFonts.beVietnamPro(
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: GoogleFonts.beVietnamPro(
          fontSize: 16,
        ),
        bodyMedium: GoogleFonts.beVietnamPro(
          fontSize: 14,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom
          //thiết lập kiểu mặc định cho ElevatedButton
          (
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 52),
          //yêu cầu nút rộng theo không gian bố cục cho phép, cao tối thiểu 52 đơn vị logic
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            //bo gốc với bán kính 12
          ),
          textStyle: GoogleFonts.beVietnamPro(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom( //nút viền
          foregroundColor: primaryColor,
          minimumSize: const Size(double.infinity, 52),
          side: const BorderSide(
            color: primaryColor,
            width: 1.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.beVietnamPro(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // ---- Dark mode ----
  static const Color darkBackground = Color(0xFF101513);
  static const Color darkSurface = Color(0xFF1B2420);

  static ThemeData get darkTheme => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    primaryColor: primaryColor,
    scaffoldBackgroundColor: darkBackground,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: Brightness.dark,
      surface: darkSurface,
    ),
    cardColor: darkSurface,
    dialogTheme: const DialogThemeData(backgroundColor: darkSurface),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: darkSurface,
      surfaceTintColor: Colors.transparent,
    ),
  );
}

/// Màu tự đổi theo Light/Dark. Dùng: context.pageBg, context.surfaceBg ...
extension AppPalette on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get pageBg =>
      isDark ? AppTheme.darkBackground : AppTheme.backgroundColor;
  Color get surfaceBg => isDark ? AppTheme.darkSurface : Colors.white;
  Color get softBg =>
      isDark ? const Color(0xFF26312C) : const Color(0xFFF4F6F4);
  Color get ink => isDark ? const Color(0xFFE8EEEB) : const Color(0xFF18201D);
  Color get inkMuted =>
      isDark ? const Color(0xFF9DAAA4) : const Color(0xFF69736E);
  Color get hairline =>
      isDark ? const Color(0xFF33403A) : const Color(0xFFE2E7E4);
  // Xanh thương hiệu: sáng hơn một chút trong dark mode để đọc được.
  Color get brand => isDark ? const Color(0xFF3FAF86) : AppTheme.primaryColor;
}
