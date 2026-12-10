import 'package:pcttcuongloi/core/theme/tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Tỉ lệ tương phản WCAG 2.x giữa hai màu.
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('công thức tương phản đúng với mốc đã biết', () {
    expect(contrast(const Color(0xFF000000), const Color(0xFFFFFFFF)), closeTo(21, 0.01));
    expect(contrast(const Color(0xFF777777), const Color(0xFFFFFFFF)), closeTo(4.48, 0.01));
  });

  group('nhãn cấp đạt tối thiểu 4,5:1', () {
    for (final c in CapLevel.values) {
      test('${c.label} - nhạt: chữ cap-${c.number}-ink trên cap-${c.number}-soft', () {
        expect(contrast(c.ink, c.soft), greaterThanOrEqualTo(4.5));
      });
      test('${c.label} - đặc: chữ trên cap-${c.number}', () {
        expect(contrast(c.onSolid, c.solid), greaterThanOrEqualTo(4.5));
      });
    }

    test('chữ nhãn đặc cấp 0-2 là ink, cấp 3 là trắng', () {
      for (final c in [CapLevel.c0, CapLevel.c1, CapLevel.c2]) {
        expect(c.onSolid, AppColors.ink);
      }
      expect(CapLevel.c3.onSolid, AppColors.base100);
    });

    test('nhãn cấp xám khi hết hiệu lực hoặc đã thu hồi', () {
      expect(contrast(AppColors.muted, AppColors.base200), greaterThanOrEqualTo(4.5)); // thẻ tin
      expect(contrast(AppColors.ink2, AppColors.base100), greaterThanOrEqualTo(4.5)); // dải đầu màn chi tiết
    });
  });
}
