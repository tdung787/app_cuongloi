import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// ThemeData lấy hoàn toàn từ token, để widget Material dùng trực tiếp (TextField, Switch,
/// SnackBar, BottomSheet, Tooltip…) cũng đúng "Áo chàm". Chỉ có nền sáng.
ThemeData buildAppTheme() {
  const scheme = ColorScheme.light(
    primary: AppColors.primary,
    onPrimary: AppColors.base100,
    secondary: AppColors.secondary,
    onSecondary: AppColors.cham900,
    error: AppColors.error,
    onError: AppColors.base100,
    surface: AppColors.base100,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    outline: AppColors.line,
    outlineVariant: AppColors.line,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: AppText.family,
    scaffoldBackgroundColor: AppColors.base200,
    splashFactory: NoSplash.splashFactory,
    textTheme: TextTheme(
      displaySmall: AppText.display,
      headlineMedium: AppText.h1,
      titleLarge: AppText.h2,
      titleMedium: AppText.h3,
      bodyLarge: AppText.body,
      bodyMedium: AppText.body,
      bodySmall: AppText.bodySm,
      labelLarge: AppText.button,
      labelMedium: AppText.fieldLabel,
      labelSmall: AppText.caption,
    ),
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1, space: 1),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: AppColors.primary),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(AppColors.base100),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.disabled)
            ? AppColors.base200
            : s.contains(WidgetState.selected)
            ? AppColors.primary
            : AppColors.line,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.disabled) ? AppColors.line : Colors.transparent,
      ),
      // M3 thu nhỏ núm khi tắt nếu không có icon; icon rỗng giữ núm to như ảnh thiết kế.
      thumbIcon: const WidgetStatePropertyAll(Icon(null)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.cham950,
      contentTextStyle: AppText.bodySm.copyWith(color: AppColors.base100),
      actionTextColor: AppColors.la300,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.control)),
      insetPadding: const EdgeInsets.fromLTRB(AppSpace.screen, 0, AppSpace.screen, AppSpace.gap),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.base100,
      surfaceTintColor: Colors.transparent,
      elevation: AppShadow.sheetElevation,
      modalElevation: AppShadow.sheetElevation,
      shadowColor: AppColors.cham950,
      showDragHandle: true,
      dragHandleColor: AppColors.line,
      dragHandleSize: AppSize.sheetHandle,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: AppColors.cham950, borderRadius: BorderRadius.circular(AppRadius.badge)),
      textStyle: AppText.body.copyWith(color: AppColors.base100),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primary),
  );
}
