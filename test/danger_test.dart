import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pcttcuongloi/core/data/user_store.dart';
import 'package:pcttcuongloi/core/location/location_service.dart';
import 'package:pcttcuongloi/core/theme/tokens.dart';
import 'package:pcttcuongloi/core/utils/json.dart';
import 'package:pcttcuongloi/core/utils/text.dart';
import 'package:pcttcuongloi/features/catalog/domain/areas.dart';
import 'package:pcttcuongloi/features/danger/data/danger_repository.dart';
import 'package:pcttcuongloi/features/danger/domain/alert_limiter.dart';
import 'package:pcttcuongloi/features/danger/domain/danger.dart';
import 'package:pcttcuongloi/features/danger/presentation/danger_alerts.dart';
import 'package:pcttcuongloi/features/danger/presentation/emergency_alert_page.dart';
import 'package:pcttcuongloi/features/map/domain/map_point.dart';
import 'package:pcttcuongloi/features/map/domain/shelters.dart';
import 'package:pcttcuongloi/features/map/presentation/map_canvas.dart';
import 'package:pcttcuongloi/features/map/presentation/painted_map_canvas.dart';
import 'package:pcttcuongloi/features/warnings/domain/warning.dart';

import 'support/danger_fakes.dart';
import 'support/fakes.dart';
import 'support/harness.dart';

void main() {
  setUpAll(loadFonts);

  group('Khoảng cách', () {
    test('0,001 độ vĩ khoảng 111 m; đối xứng; cùng chỗ là 0', () {
      expect(distanceMeters(22.33, 106.14, 22.331, 106.14), closeTo(111.2, 0.1));
      expect(distanceMeters(22.33, 106.14, 22.331, 106.141), distanceMeters(22.331, 106.141, 22.33, 106.14));
      expect(distanceMeters(22.33, 106.14, 22.33, 106.14), 0);
      // Hướng đông: kinh độ co theo cos(vĩ độ) (22,33° → 0,925).
      expect(distanceMeters(22.33, 106.14, 22.33, 106.141), closeTo(102.9, 0.1));
    });
  });

  group('Điều kiện báo (mục 19)', () {
    final cao = riskPoint(p121, 'cao', stt: 121);

    DangerState assess(
      LatLon at,
      List<MapPoint> points, [
      List<Warning> warnings = const [],
      String? area = myArea,
      Map<String, String> pointAreas = const {},
    ]) => assessDanger(me: at, points: points, warnings: warnings, area: area, pointAreas: pointAreas);

    test('trong 300 m của điểm Cao, Rất cao thì dải nhắc; ngoài 300 m hoặc mức thấp hơn thì không', () {
      expect(Pending.dangerRadius, 300);
      expect(assess(north(p121, 290), [cao]).alert, DangerAlert.reminder);
      expect(assess(north(p121, 290), [cao]).near!.meters, closeTo(290, 0.5));
      expect(assess(north(p121, 310), [cao]).alert, isNull);
      expect(assess(north(p121, 50), [riskPoint(p121, 'rat_cao')]).alert, DangerAlert.reminder);
      for (final code in ['trung_binh', 'thap', null]) {
        expect(assess(north(p121, 50), [riskPoint(p121, code.toString())]).alert, isNull, reason: '$code');
      }
    });

    test('nhiều điểm thì lấy điểm gần nhất; cấp của dải theo mức điểm', () {
      final far = riskPoint(north(p121, 200), 'rat_cao', stt: 2);
      final s = assess(north(p121, 100), [far, cao]);
      expect(s.near!.point.stt, 121);
      expect(s.level, CapLevel.c2); // Cao
      expect(assess(north(p121, 190), [far, cao]).level, CapLevel.c3); // gần điểm Rất cao hơn
    });

    test(
      'khu vực có bản tin cấp 2 đang hiệu lực (trạng thái của máy chủ) thì báo; hết hiệu lực, thu hồi thì không',
      () {
        expect(assess(me, [], [warning()]).alert, DangerAlert.warning);
        expect(assess(me, [], [warning(status: 'het_hieu_luc')]).alert, isNull);
        expect(assess(me, [], [warning(status: 'da_thu_hoi')]).alert, isNull);
        expect(assess(me, [], [warning(cap: 1)]).alert, isNull);
        expect(assess(me, [cao], [warning(cap: 1)]).alert, DangerAlert.reminder);
      },
    );

    test('bản tin loại ngap (ngập, lũ quét) tính cả điểm lũ quét mức Cao, Rất cao; bản tin sạt lở thì không', () {
      for (final code in ['cao', 'rat_cao']) {
        final flash = riskPoint(p121, code, stt: 5, kind: PointKind.flashFlood);
        final cap3Flood = assess(north(p121, 120), [flash], [warning(cap: 3, kind: 'ngap')]);
        expect(cap3Flood.alert, DangerAlert.emergency, reason: code);
        expect(cap3Flood.near!.point.kind, PointKind.flashFlood);
        // Bản tin sạt lở không gắn với điểm lũ quét: chỉ hộp báo cấp 3, không màn khẩn.
        expect(assess(north(p121, 120), [flash], [warning(cap: 3)]).alert, DangerAlert.warning, reason: code);
      }
      // Điểm lũ quét mức Trung bình không tạo vùng nguy hiểm.
      final medium = riskPoint(p121, 'trung_binh', stt: 6, kind: PointKind.flashFlood);
      expect(assess(north(p121, 120), [medium], [warning(cap: 3, kind: 'ngap')]).alert, DangerAlert.warning);
      expect(
        assess(north(p121, 120), [riskPoint(p121, 'cao', kind: PointKind.flashFlood)]).alert,
        DangerAlert.reminder,
      );
    });

    test('bản tin không phủ thôn của máy thì không báo; bản tin toàn xã chỉ tính khi máy ở trong xã', () {
      expect(
        assess(
          me,
          [cao],
          [
            warning(areas: ['Thôn Bản Pìn']),
          ],
        ).alert,
        DangerAlert.reminder,
      );
      expect(assess(me, [], [warning(areas: [])]).alert, DangerAlert.warning); // khu_vuc rỗng: toàn xã
      expect(assess(me, [], [warning(areas: [])], null).alert, isNull); // ngoài xã
    });

    test('cấp 3 và trong vùng của điểm cùng loại thiên tai thì màn khẩn; khác loại thì chỉ báo bản tin', () {
      final s = assess(me, [cao], [warning(cap: 3)]);
      expect(s.alert, DangerAlert.emergency);
      expect(s.near!.point.stt, 121);
      expect(s.level, CapLevel.c3);
      expect(s.pointKey, 'diem:${cao.key}');

      final flood = riskPoint(p121, 'cao', kind: PointKind.flood, stt: 9);
      expect(assess(me, [flood], [warning(cap: 3)]).alert, DangerAlert.warning); // sạt lở không ghép với điểm ngập
      // `ngap` (ngập, lũ quét) ghép với cả điểm ngập và điểm sạt lở.
      expect(assess(me, [flood], [warning(cap: 3, kind: 'ngap')]).alert, DangerAlert.emergency);
      expect(assess(me, [cao], [warning(cap: 3, kind: 'ngap')]).alert, DangerAlert.emergency);
      expect(assess(me, [], [warning(cap: 3)]).alert, DangerAlert.warning);
      expect(assess(me, [], [warning(cap: 3)]).pointKey, isNull);
    });

    test('bản tin chung (rét, nắng nóng, hạn hán…) không bật hộp báo hay màn khẩn, kể cả cấp 3', () {
      expect(assess(me, [], [warning(kind: 'chung')]).alert, isNull);
      expect(assess(me, [cao], [warning(cap: 3, kind: 'chung')]).alert, DangerAlert.reminder);
      for (final kind in ['sat_lo', 'ngap']) {
        expect(assess(me, [], [warning(kind: kind)]).alert, DangerAlert.warning, reason: kind);
      }
      // Có cả hai loại: hộp báo theo bản tin gắn với địa điểm.
      expect(assess(me, [], [warning(id: 1, cap: 3, kind: 'chung'), warning(id: 2)]).warning!.id, 2);
    });

    test('bản tin cấp 3 thiếu hoặc sai loai: hộp báo khi phủ thôn của máy, không bật màn khẩn', () {
      for (final loai in [null, 'ma-la', 7]) {
        Warning w({int cap = 3, List<String> areas = const [myArea], String status = 'dang_hieu_luc'}) =>
            Warning.fromJson({...warningJson(cap: cap, areas: areas, status: status), 'loai': loai});
        // Ngay cạnh điểm Cao cũng chỉ là hộp báo.
        expect(assess(me, [cao], [w()]).alert, DangerAlert.warning, reason: '$loai');
        expect(assess(me, [], [w(areas: [])]).alert, DangerAlert.warning, reason: 'toàn xã');
        expect(assess(me, [], [w(areas: [])], null).alert, isNull, reason: 'ngoài xã');
        // Chỉ khớp qua thôn của điểm thì không báo: không biết bản tin có liên quan tới điểm đó không.
        final other = w(areas: ['Thôn Bản Pìn']);
        expect(assess(me, [cao], [other], myArea, {cao.key: 'Thôn Bản Pìn'}).alert, DangerAlert.reminder);
        expect(assess(me, [], [w(cap: 2)]).alert, isNull);
        expect(assess(me, [], [w(status: 'het_hieu_luc')]).alert, isNull);
      }
      // Có bản tin cấp 3 rõ loại cho điểm gần máy thì vẫn là màn khẩn.
      final unknown = Warning.fromJson({...warningJson(id: 9, cap: 3), 'loai': null});
      expect(assess(me, [cao], [unknown, warning(cap: 3)]).alert, DangerAlert.emergency);
    });

    test('bản tin chưa tới giờ hiệu lực không báo', () {
      expect(assess(me, [cao], [warning(cap: 3, status: 'chua_hieu_luc')]).alert, DangerAlert.reminder);
    });

    group('điểm ngập', () {
      final noLevel = riskPoint(p121, null, kind: PointKind.flood, stt: 132);
      final floodCap3 = warning(cap: 3, kind: 'ngap');

      test('không có bản tin ngập cấp 3 ở thôn: điểm ngập chưa có mức không tạo dải nhắc hay vòng', () {
        expect(noLevel.level, isNull);
        for (final warnings in [
          const <Warning>[],
          [warning(cap: 2, kind: 'ngap')],
          [warning(cap: 3)], // sạt lở
          [warning(cap: 3, kind: 'ngap', status: 'het_hieu_luc')],
          [
            warning(cap: 3, kind: 'ngap', areas: ['Thôn Bản Pìn']),
          ],
        ]) {
          final s = assess(north(p121, 50), [noLevel], warnings);
          expect(s.near, isNull);
          expect(s.alert, isNot(DangerAlert.emergency));
        }
      });

      test('thôn có bản tin ngập cấp 3: trong 200 m của điểm ngập thì màn khẩn, ngoài 200 m chỉ báo bản tin', () {
        expect(Pending.floodDangerRadius, 200);
        final s = assess(north(p121, 190), [noLevel], [floodCap3]);
        expect((s.alert, s.near!.point.stt, s.level), (DangerAlert.emergency, 132, CapLevel.c3));
        final out = assess(north(p121, 210), [noLevel], [floodCap3]);
        expect((out.alert, out.near), (DangerAlert.warning, null));
      });

      test('điểm ngập có mức: theo quy tắc Cao, Rất cao trong 300 m như điểm sạt lở', () {
        final high = riskPoint(p121, 'cao', kind: PointKind.flood);
        final low = riskPoint(p121, 'thap', kind: PointKind.flood);
        expect(assess(north(p121, 290), [high]).alert, DangerAlert.reminder);
        expect(assess(north(p121, 290), [high], [floodCap3]).alert, DangerAlert.emergency);
        expect(assess(north(p121, 50), [low], [floodCap3]).alert, DangerAlert.warning);
      });
    });

    test('bản tin ở thôn của máy hoặc của điểm, hoặc toàn xã: cấp 3 màn khẩn, cấp 2 hộp báo; thôn khác thì không', () {
      for (final (cap, expected) in [(3, DangerAlert.emergency), (2, DangerAlert.warning)]) {
        for (final (kind, code, warningKind) in [
          (PointKind.landslide, 'cao', 'sat_lo'),
          (PointKind.flashFlood, 'cao', 'ngap'),
          (PointKind.flood, null, 'ngap'),
        ]) {
          final p = riskPoint(p121, code, kind: kind);
          DangerAlert? alertFor(List<String> areas, {String? area = 'B', LatLon? at}) => assess(
            at ?? me,
            [p],
            [warning(cap: cap, kind: warningKind, areas: areas)],
            area,
            {p.key: 'Thôn A'},
          ).alert;
          expect(alertFor(['Thôn A']), expected, reason: '$kind cấp $cap: thôn của điểm');
          expect(alertFor(['Thôn B']), expected, reason: '$kind cấp $cap: thôn của máy');
          expect(alertFor([]), expected, reason: '$kind cấp $cap: toàn xã');
          expect(
            alertFor(['Thôn C']),
            code == null ? isNull : DangerAlert.reminder,
            reason: '$kind cấp $cap: thôn khác',
          );
          expect(alertFor(['Thôn A'], area: null), expected, reason: '$kind cấp $cap: máy ngay ngoài ranh giới xã');
          expect(alertFor(['Thôn A'], at: north(p121, 310)), isNull, reason: '$kind cấp $cap: ngoài vùng của điểm');
        }
      }
    });

    test(
      'chỉ khớp qua thôn của điểm thì nearbyOnly (tiêu đề "gần vùng cảnh báo"); thôn của máy, toàn xã thì không',
      () {
        final p = riskPoint(p121, 'cao');
        for (final cap in [3, 2]) {
          bool nearbyOnly(List<String> areas, {String? area = 'B'}) =>
              assess(me, [p], [warning(cap: cap, areas: areas)], area, {p.key: 'Thôn A'}).nearbyOnly;
          expect(nearbyOnly(['Thôn A']), isTrue, reason: 'cấp $cap');
          expect(nearbyOnly(['Thôn A', 'Thôn B']), isFalse, reason: 'cấp $cap');
          expect(nearbyOnly(['Thôn B']), isFalse, reason: 'cấp $cap');
          expect(nearbyOnly([]), isFalse, reason: 'cấp $cap: toàn xã');
          expect(nearbyOnly([], area: null), isTrue, reason: 'cấp $cap: toàn xã, máy ngay ngoài ranh giới xã');
        }
      },
    );

    test('hai bản tin cấp 2: gần điểm thì báo bản tin của điểm trước bản tin của thôn máy', () {
      final p = riskPoint(p121, null, kind: PointKind.flood);
      final warnings = [
        warning(id: 1, areas: ['Thôn B']),
        warning(id: 2, kind: 'ngap', areas: ['Thôn A']),
      ];
      expect(assess(me, [p], warnings, 'B', {p.key: 'Thôn A'}).warning!.id, 2);
      expect(assess(north(p121, 210), [p], warnings, 'B', {p.key: 'Thôn A'}).warning!.id, 1);
    });

    test('vòng trên bản đồ: từ mức phóng 15 thì vẽ hết; nhìn xa thì chỉ điểm trong 1 km quanh vị trí của tôi', () {
      final near = riskPoint(north(p121, 900), 'cao', stt: 1);
      final far = riskPoint(north(p121, 1100), 'rat_cao', stt: 2);
      final medium = riskPoint(p121, 'trung_binh', stt: 3);
      final flood = riskPoint(p121, null, kind: PointKind.flood, stt: 4);
      List<(int?, double)> zones(double zoom, {LatLon? user, Set<String> severeFlood = const {}}) => [
        for (final z in MapScene(
          extent: (west: 106, south: 22, east: 107, north: 23),
          points: [near, far, medium, flood],
          user: user,
          severeFlood: severeFlood,
        ).dangerZones(zoom))
          (z.point.stt, z.radius),
      ];
      expect(zones(15), [(1, 300.0), (2, 300.0)]);
      expect(zones(14.9), isEmpty);
      expect(zones(12, user: p121), [(1, 300.0)]);
      expect(zones(12, user: p121, severeFlood: {flood.key}), [(1, 300.0), (4, 200.0)]);
    });

    test('cấp 3 ngoài 300 m của điểm thì chưa bật màn khẩn', () {
      expect(assess(north(p121, 320), [cao], [warning(cap: 3)]).alert, DangerAlert.warning);
    });
  });

  group('Thôn của vị trí, so tên thôn', () {
    Json polygon(String name, double w, double s, double e, double n) => {
      'properties': {'ten': name},
      'geometry': {
        'type': 'Polygon',
        'coordinates': [
          [
            [w, s],
            [e, s],
            [e, n],
            [w, n],
            [w, s],
          ],
        ],
      },
    };
    final hamlets = {
      'features': [polygon('Nà A', 106.13, 22.32, 106.15, 22.34), polygon('Bản B', 106.17, 22.28, 106.19, 22.30)],
    };
    final noBoundaries = {
      'features': [
        {
          'properties': {'ten': 'Nà A'},
          'geometry': null,
        },
      ],
    };
    final border = {
      'features': [polygon('Cường Lợi', 106.10, 22.25, 106.25, 22.40)],
    };
    const points = <AreaPoint>[
      (name: 'Thôn Bản B', lat: 22.33178, lon: 106.14581), // gần [me] nhất, nhưng [me] nằm trong Nà A
      (name: 'Thôn Nà A', lat: 22.29538, lon: 106.18434),
    ];

    test(
      'chuẩn hoá tên thôn: bỏ "(…)", bỏ "Thôn "/"Xóm " (giữ "Bản"), gộp khoảng trắng, không phân biệt hoa thường',
      () {
        expect(hamletKey('Thôn Bản Cằm'), 'bản cằm');
        expect(hamletKey('Bản Cằm'), 'bản cằm');
        expect(hamletKey('  thôn   Bản  Cằm (22.28, 106.15) '), 'bản cằm');
        expect(hamletKey('Xóm Nà Chè'), 'nà chè');
        expect(hamletKey('THÔN Nà Chè'), 'nà chè');
        expect(hamletKey('Bản Pìn'), 'bản pìn', reason: '"Bản" là một phần của tên');
        expect(sameHamlet('Thôn Bản Cằm', 'Bản Cằm'), isTrue);
        expect(sameHamlet('Thôn Bản Cằm', 'Cằm'), isFalse);
        expect(sameHamlet('Thôn Nà Chè', 'Nà Nưa'), isFalse);
      },
    );

    test('lớp xóm có ranh giới: thôn là xóm chứa vị trí, không theo điểm đo gần nhất; ngoài xã là null', () {
      expect(areaAt(me, hamlets: hamlets, border: border, points: points), 'Nà A');
      expect(areaAt((lat: 22.29, lon: 106.18), hamlets: hamlets, border: border, points: points), 'Bản B');
      expect(areaAt((lat: 21, lon: 105), hamlets: hamlets, border: border, points: points), isNull);
      // Trong xã mà không thuộc vùng xóm nào (lớp thiếu xóm): điểm đo gần nhất.
      expect(areaAt((lat: 22.27, lon: 106.2), hamlets: hamlets, border: border, points: points), 'Thôn Nà A');
    });

    test('lớp xóm chưa có ranh giới: điểm đo gần nhất, chỉ khi ở trong ranh giới xã', () {
      expect(areaAt(me, hamlets: noBoundaries, border: border, points: points), 'Thôn Bản B');
      expect(areaAt(me, hamlets: null, border: border, points: points), 'Thôn Bản B');
      expect(areaAt((lat: 21, lon: 105), hamlets: noBoundaries, border: border, points: points), isNull);
      expect(areaAt(me, hamlets: noBoundaries, border: null, points: points), isNull);
    });

    test('điểm thời tiết của thôn: điểm cùng tên thôn; không có thì điểm đo gần tâm xóm nhất', () {
      expect(
        hamletPointName('Nà A', hamlets: hamlets, points: points),
        'Thôn Nà A',
        reason: 'cùng tên, dù ở xa',
      );
      expect(hamletPointName('Bản B', hamlets: hamlets, points: points), 'Thôn Bản B');
      const others = <AreaPoint>[(name: 'Trạm 1', lat: 22.29, lon: 106.18), (name: 'Trạm 2', lat: 22.33, lon: 106.14)];
      expect(hamletPointName('Bản B', hamlets: hamlets, points: others), 'Trạm 1');
      expect(hamletPointName('Xóm lạ', hamlets: hamlets, points: others), isNull);
    });
  });

  group('Tên khu vực của máy chủ kèm toạ độ', () {
    const kv4 = 'Khu vực 4 (22.296, 106.146)';
    const kv6 = 'Khu vực 6 (22.259, 106.223)';

    test('bỏ phần "(…)" ở cuối tên', () {
      expect(areaName(kv4), 'Khu vực 4');
      expect(areaName('Khu vực 4'), 'Khu vực 4');
      expect(areaName('Trung tâm xã'), 'Trung tâm xã');
      expect(warning(areas: const [kv4, kv6]).areas, ['Khu vực 4', 'Khu vực 6']);
      expect(warning(areas: const [kv4, kv6]).areaText, 'Khu vực 4, Khu vực 6');
    });

    test('máy ở Khu vực 4 được tính là trong vùng bản tin "$kv4"', () {
      final w = warning(areas: const [kv4, kv6]);
      expect(warningCovers(w, 'Khu vực 4'), isTrue);
      expect(warningCovers(w, 'Khu vực 5'), isFalse);
      expect(
        assessDanger(me: me, points: const [], warnings: [w], area: 'Khu vực 4', pointAreas: const {}).alert,
        DangerAlert.warning,
      );
    });
  });

  // Dữ liệu thật ngày 12/12/2026 (test/data/danh_muc.json, xom.geojson, thoi_tiet_diem.json): danh mục và xom ghi
  // "Bản Cằm", điểm thời tiết ghi "Thôn Bản Cằm". Bản tin giả ghi khu_vuc như điểm thời tiết.
  group('Thôn thật: bản tin khu_vuc ["Thôn Bản Cằm"]', () {
    // Điểm thời tiết "Thôn Bản Cằm" nằm trong vùng xóm Bản Cằm; điểm "Thôn Văn Học" nằm trong xóm Văn Học.
    const inBanCam = (lat: 22.28569, lon: 106.1594);
    const inVanHoc = (lat: 22.27971, lon: 106.14343);
    final xom = jsonDecode(File('test/data/xom.geojson').readAsStringSync()) as Json;
    final border = jsonDecode(File('test/data/ranh-gioi.geojson').readAsStringSync()) as Json;
    final points = [
      for (final p in (jsonDecode(File('test/data/thoi_tiet_diem.json').readAsStringSync()) as List).cast<Json>())
        (name: p['ten']! as String, lat: (p['lat']! as num).toDouble(), lon: (p['lon']! as num).toDouble()),
    ];
    final catalog = jsonDecode(File('test/data/danh_muc.json').readAsStringSync()) as Json;
    Json banCamWarning() => warningJson(id: 50, areas: const ['Thôn Bản Cằm']);

    test('tên thôn ở danh mục, xom.geojson và điểm thời tiết ghép được với nhau', () {
      final names = (catalog['thon']! as List).cast<String>();
      final xomNames = [
        for (final f in (xom['features']! as List).cast<Json>()) (f['properties']! as Json)['ten']! as String,
      ];
      expect(names, hasLength(9));
      for (final n in names) {
        expect(xomNames.where((x) => sameHamlet(x, n)), hasLength(1), reason: 'xom.geojson có $n');
        expect(points.where((p) => sameHamlet(p.name, n)), hasLength(1), reason: 'điểm thời tiết có $n');
        expect(hamletPointName(n, hamlets: xom, points: points), 'Thôn $n');
      }
    });

    test('thôn của vị trí theo ranh giới thật; bản tin "Thôn Bản Cằm" chỉ phủ máy trong Bản Cằm', () {
      expect(hasBoundaries(xom), isTrue);
      expect(areaAt(inBanCam, hamlets: xom, border: border, points: points), 'Bản Cằm');
      expect(areaAt(inVanHoc, hamlets: xom, border: border, points: points), 'Văn Học');
      expect(areaAt((lat: 21.5928, lon: 105.8442), hamlets: xom, border: border, points: points), isNull);
      final w = Warning.fromJson(banCamWarning());
      expect(warningCovers(w, 'Bản Cằm'), isTrue);
      expect(warningCovers(w, 'Văn Học'), isFalse);
    });

    for (final (place, at, dialog) in [('Bản Cằm', inBanCam, true), ('Văn Học', inVanHoc, false)]) {
      testWidgets(
        'trong app: máy đứng trong thôn $place, bản tin cấp 2 "Thôn Bản Cằm": ${dialog ? '' : 'không '}bật hộp báo',
        (tester) async {
          final env = dangerEnv(
            at: at,
            overrides: {
              '/api/danh-muc': catalog,
              '/api/canh-bao': {
                'items': [banCamWarning()],
              },
            },
          );
          phone(tester);
          await pumpApp(tester, env);
          expect(find.byType(WarningAlertDialog), dialog ? findsOneWidget : findsNothing);
          if (dialog) expect(find.text('Nguy cơ sạt lở đất · Thôn Bản Cằm'), findsOneWidget);
          expect(env.user.values[UserKey.warnedWarnings], dialog ? [50] : isNull);
        },
      );
    }

    testWidgets('màn khẩn: bản tin cấp 3 "Thôn Vũ Loan", máy gần điểm sạt lở #121 trong thôn Vũ Loan', (tester) async {
      final env = dangerEnv(
        overrides: {
          '/api/canh-bao': {
            'items': [
              warningJson(id: 51, cap: 3, areas: const ['Thôn Vũ Loan']),
            ],
          },
        },
      );
      phone(tester);
      await pumpApp(tester, env);
      expect(find.byType(EmergencyAlertPage), findsOneWidget);
    });

    testWidgets('chi tiết bản tin: thôn của người dùng (Bản Cằm) đứng đầu, so theo tên đã chuẩn hoá', (tester) async {
      final env = TestEnv(
        api: RecordedApi(
          overrides: {
            '/api/danh-muc': catalog,
            '/api/canh-bao': {
              'items': [
                warningJson(id: 52, cap: 1, areas: const ['Thôn Nà Chè', 'Thôn Bản Cằm (22.286, 106.159)']),
              ],
            },
          },
        ),
      )..user.values[UserKey.hamlet] = 'Bản Cằm';
      phone(tester);
      await pumpApp(tester, env);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/tin-tuc/canh-bao/52');
      await tester.pumpAndSettle();
      final mine = find.text('Thôn Bản Cằm - thôn của bạn');
      expect(mine, findsOneWidget);
      final m = tester.getTopLeft(mine), k = tester.getTopLeft(find.text('Thôn Nà Chè'));
      expect(m.dy < k.dy || (m.dy == k.dy && m.dx < k.dx), isTrue, reason: 'thôn của bạn đứng trước');
      expect(find.textContaining('22.286'), findsNothing);
    });
  });

  group('Giới hạn mỗi điểm 6 giờ', () {
    late DateTime wall;
    late Duration mono;
    AlertLimiter limiter([Map<String, Object?> saved = const {}]) =>
        AlertLimiter(saved: saved, wallNow: () => wall, elapsed: () => mono);

    setUp(() {
      wall = DateTime(2026, 12, 10, 14);
      mono = const Duration(hours: 100);
    });

    test('đã báo thì 6 giờ sau mới báo lại; điểm khác vẫn báo', () {
      expect(Pending.dangerRepeat, const Duration(hours: 6));
      final l = limiter();
      expect(l.canAlert('a'), isTrue);
      l.mark('a');
      mono += const Duration(hours: 5, minutes: 59);
      wall = wall.add(const Duration(hours: 5, minutes: 59));
      expect(l.canAlert('a'), isFalse);
      expect(l.canAlert('b'), isTrue);
      mono += const Duration(minutes: 1);
      expect(l.canAlert('a'), isTrue);
    });

    test('vặn giờ máy tới hay lùi khi app đang mở không đổi giới hạn', () {
      final l = limiter()..mark('a');
      wall = wall.add(const Duration(hours: 7)); // vặn tới
      mono += const Duration(minutes: 10);
      expect(l.canAlert('a'), isFalse);
      wall = wall.subtract(const Duration(days: 3)); // vặn lùi
      mono += const Duration(hours: 6);
      expect(l.canAlert('a'), isTrue);
    });

    test('mở lại app: nhớ lần báo đã lưu; giờ máy bị lùi thì chỉ chặn thêm tối đa 6 giờ, không chặn mãi', () {
      final first = limiter()..mark('a');
      final saved = first.toJson();
      expect(saved.keys, ['a']);

      wall = wall.add(const Duration(hours: 2));
      mono = Duration.zero; // máy khởi động lại: đồng hồ đơn điệu chạy lại từ 0
      final reopened = limiter(saved);
      expect(reopened.canAlert('a'), isFalse);
      mono += const Duration(hours: 4);
      expect(reopened.canAlert('a'), isTrue);

      // Giờ máy lùi 2 ngày: lần báo đã lưu nằm ở tương lai.
      wall = DateTime(2026, 12, 8, 14);
      mono = Duration.zero;
      final back = limiter(saved);
      expect(back.canAlert('a'), isFalse);
      mono += const Duration(hours: 6);
      expect(back.canAlert('a'), isTrue);
    });

    test('lần báo quá 6 giờ không lưu nữa; dữ liệu hỏng thì bỏ qua', () {
      final l = limiter({'cu': DateTime(2026, 12, 10, 7).toIso8601String(), 'hong': 'abc', 'so': 3})..mark('moi');
      expect(l.canAlert('cu'), isTrue);
      expect(l.toJson().keys, ['moi']);
    });
  });

  group('Trong app', () {
    testWidgets(
      'trong vùng 300 m của điểm Cao, không có bản tin ở khu vực: dải nhắc trên Trang chủ và Bản đồ, không báo',
      (tester) async {
        // Dữ liệu xóm mẫu không phủ vị trí máy: bản tin Rét hại toàn xã không tính.
        final env = dangerEnv();
        phone(tester);
        await pumpApp(tester, env);
        expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsOneWidget);
        expect(find.text('Nguy cơ Cao · cách khoảng 150 m'), findsOneWidget);
        expect(find.byType(WarningAlertDialog), findsNothing);
        expect(find.byType(EmergencyAlertPage), findsNothing);
        expect(env.alarm.starts, isEmpty);

        await openTab(tester, 'Bản đồ');
        expect(find.text('Bạn đang ở gần điểm sạt lở #121').hitTestable(), findsOneWidget);
        final scene = tester.widget<PaintedMapCanvas>(find.byType(PaintedMapCanvas)).args.scene;
        expect(scene.userLevel, CapLevel.c2);
        expect(scene.dangerZones(12).map((z) => z.point.stt), contains(121), reason: 'trong 1 km quanh vị trí của tôi');

        // "Xem" mở chi tiết điểm.
        await tester.tap(find.bySemanticsLabel('Xem Điểm sạt lở #121').hitTestable());
        await tester.pumpAndSettle();
        expect(find.text('Mức nguy cơ: Cao'), findsOneWidget);
      },
    );

    testWidgets('bản tin ngập cấp 3, cách điểm ngập 120 m: màn khẩn; sau đó dải và vòng 200 m trên Bản đồ', (
      tester,
    ) async {
      phone(tester);
      await pumpApp(tester, floodEnv());
      expect(find.byType(EmergencyAlertPage), findsOneWidget);
      expect(find.text('Bạn đang cách điểm ngập #152 khoảng 120 m'), findsOneWidget);
      await tester.tap(find.text('Tôi đã an toàn'));
      await tester.pumpAndSettle();
      await openTab(tester, 'Bản đồ');
      expect(find.text('Bạn đang ở gần điểm ngập #152').hitTestable(), findsOneWidget);
      expect(find.text('Ngập, lũ quét · cách khoảng 120 m').hitTestable(), findsOneWidget);
      final scene = tester.widget<PaintedMapCanvas>(find.byType(PaintedMapCanvas)).args.scene;
      final zone = scene.dangerZones(12).singleWhere((z) => z.point.stt == 152);
      expect((zone.radius, zone.color), (200.0, Pending.floodPointColor));
      await tester.tap(find.bySemanticsLabel('Chú giải').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Vòng 200 m quanh điểm ngập, khi có bản tin ngập cấp 3'), findsOneWidget);
    });

    // Dữ liệu thật: điểm ngập #140 thuộc Văn Học, vị trí máy cách 150 m đã sang Bản Cằm.
    // Cấp 3: màn khẩn. Cấp 2: hộp báo, không có dải nhắc; bỏ lớp sạt lở vì điểm Cao #53 cách 193 m cũng bật hộp báo.
    for (final cap in [3, 2]) {
      for (final (label, areas, alerts) in [
        ('chỉ thôn của điểm (Văn Học)', ['Thôn Văn Học'], true),
        ('toàn xã', <String>[], true),
        ('chỉ thôn khác (Nà Chè)', ['Thôn Nà Chè'], false),
      ]) {
        testWidgets('ở Bản Cằm, cách điểm ngập #140 của Văn Học 150 m, bản tin ngập cấp $cap $label', (tester) async {
          final env = dangerEnv(
            at: (lat: 22.29348, lon: 106.144179),
            overrides: {
              '/api/canh-bao': {
                'items': [warningJson(id: 61, cap: cap, kind: 'ngap', areas: areas)],
              },
              if (cap == 2)
                '/api/ban-do/lop/diem-sat-lo.geojson': {'type': 'FeatureCollection', 'features': <Object?>[]},
            },
          );
          phone(tester);
          await pumpApp(tester, env);
          final container = ProviderScope.containerOf(tester.element(find.byType(Navigator).first));
          expect(container.read(locationAreaProvider), 'Bản Cằm');
          expect(find.byType(EmergencyAlertPage), alerts && cap == 3 ? findsOneWidget : findsNothing);
          expect(find.byType(WarningAlertDialog), alerts && cap == 2 ? findsOneWidget : findsNothing);
          if (cap == 2) expect(find.textContaining('Bạn đang ở gần điểm'), findsNothing);
          // Chỉ khớp qua thôn của điểm: "ở gần vùng cảnh báo"; toàn xã thì máy đang ở trong vùng.
          final nearbyOnly = alerts && areas.isNotEmpty;
          expect(find.text(nearbyAlertTitle), nearbyOnly ? findsOneWidget : findsNothing);
          expect(
            find.text('Bạn đang ở trong vùng cảnh báo'),
            alerts && cap == 2 && !nearbyOnly ? findsOneWidget : findsNothing,
          );
          if (nearbyOnly) expect(find.text('Ngập, lũ quét · Thôn Văn Học'), findsOneWidget);
          if (!alerts || cap == 2) return;
          expect(find.text('Bạn đang cách điểm ngập #140 khoảng 150 m'), findsOneWidget);
          await tester.tap(find.text('Tôi đã an toàn'));
          await tester.pumpAndSettle();
        });
      }
    }

    testWidgets('không có bản tin ngập cấp 3: đứng cạnh điểm ngập không có dải nhắc', (tester) async {
      phone(tester);
      await pumpApp(tester, dangerEnv(at: north(p152, 50)));
      expect(find.textContaining('Bạn đang ở gần'), findsNothing);
      expect(find.byType(EmergencyAlertPage), findsNothing);
    });

    testWidgets('"Xem" trên Trang chủ mở tab Bản đồ ở chi tiết điểm', (tester) async {
      phone(tester);
      await pumpApp(tester, dangerEnv());
      await tester.tap(find.bySemanticsLabel('Xem Điểm sạt lở #121'));
      await tester.pumpAndSettle();
      expect(find.text('Mức nguy cơ: Cao'), findsOneWidget);
    });

    testWidgets('đi ra khỏi vùng thì dải biến mất; theo dõi vị trí dừng khi app chạy nền, chạy lại khi mở', (
      tester,
    ) async {
      final env = dangerEnv();
      phone(tester);
      await pumpApp(tester, env);
      expect(env.location.watchers, 1);
      expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsOneWidget);

      env.location.moveTo(north(p121, 400));
      await tester.pumpAndSettle();
      expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsNothing);

      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      expect(env.location.watchers, 0);
      env.location.moveTo(me); // không ai nghe khi app chạy nền
      await tester.pumpAndSettle();
      expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsNothing);

      for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      expect(env.location.watchers, 1);
      env.location.moveTo(north(p121, 100));
      await tester.pumpAndSettle();
      expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsOneWidget);
    });

    testWidgets('lớp xóm có ranh giới: báo theo thôn chứa vị trí, không theo điểm đo gần nhất', (tester) async {
      // Lớp xóm thay thế: vùng "Nà Chè" bao quanh vị trí máy; điểm đo gần máy nhất vẫn là "Thôn Vũ Loan".
      final xom = {
        'type': 'FeatureCollection',
        'features': [
          {
            'type': 'Feature',
            'properties': {'ten': 'Nà Chè'},
            'geometry': {
              'type': 'Polygon',
              'coordinates': [
                [
                  [106.13, 22.32],
                  [106.15, 22.32],
                  [106.15, 22.34],
                  [106.13, 22.34],
                  [106.13, 22.32],
                ],
              ],
            },
          },
        ],
      };
      final env = dangerEnv(
        overrides: {
          '/api/ban-do/lop/xom.geojson': xom,
          '/api/canh-bao': {
            'items': [
              warningJson(id: 40, areas: const ['Thôn Nà Chè']),
              warningJson(id: 41, areas: const ['Thôn Vũ Loan']),
            ],
          },
        },
      );
      phone(tester);
      await pumpApp(tester, env);
      expect(find.byType(WarningAlertDialog), findsOneWidget);
      expect(env.user.values[UserKey.warnedWarnings], [40]);
    });

    testWidgets('chú giải có dòng vòng nguy hiểm, con số và mức lấy từ Pending', (tester) async {
      phone(tester);
      await pumpApp(tester, TestEnv());
      await openTab(tester, 'Bản đồ');
      await tester.tap(find.bySemanticsLabel('Chú giải').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Vòng 300 m quanh điểm nguy cơ Cao, Rất cao (hiện khi phóng gần)'), findsOneWidget);
    });

    testWidgets('chưa có quyền vị trí: không theo dõi, không hỏi quyền, không báo', (tester) async {
      final env = TestEnv(location: FakeLocation(position: me));
      phone(tester);
      await pumpApp(tester, env);
      expect(env.location.watchers, 0);
      expect(env.location.requests, 0);
      expect(env.prompts, isEmpty);
      expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsNothing);
    });

    testWidgets(
      'bản tin cấp 2 sạt lở: hộp báo kèm một tiếng báo, mỗi bản tin một lần trên máy; bản tin chung không bật hộp',
      (tester) async {
        final env = dangerEnv(overrides: level2());
        phone(tester);
        await pumpApp(tester, env);
        expect(find.byType(WarningAlertDialog), findsOneWidget);
        expect(find.text('Nguy cơ sạt lở đất · Thôn Vũ Loan'), findsOneWidget);
        expect(env.alarm.starts, [false]);
        expect(env.user.values[UserKey.warnedWarnings], [31]);
        expect(env.user.values[UserKey.dangerAlerts], isNull); // giới hạn 6 giờ chỉ dành cho màn khẩn

        await tester.tap(find.text('Đóng'));
        await tester.pumpAndSettle();
        expect(find.byType(WarningAlertDialog), findsNothing); // bản tin rét hại không bật hộp

        // Đi ra rồi quay lại, mở lại app sau 7 giờ: bản tin đã báo không bật lại.
        env.location.moveTo(north(p121, 2000));
        await tester.pumpAndSettle();
        env.location.moveTo(me);
        await tester.pumpAndSettle();
        expect(find.byType(WarningAlertDialog), findsNothing);
        env.now = env.now.add(const Duration(hours: 7));
        await pumpApp(tester, env, key: UniqueKey());
        expect(find.byType(WarningAlertDialog), findsNothing);
        expect(env.alarm.starts, [false]);
      },
    );

    testWidgets('bản tin cấp 3 không rõ loại: hộp báo một lần, không màn khẩn; bản tin cấp 2 cùng thôn báo tiếp theo', (
      tester,
    ) async {
      final env = dangerEnv(
        overrides: {
          '/api/canh-bao': {
            'items': [
              warningJson(id: 31),
              {...warningJson(id: 33, cap: 3), 'tieu_de': 'Dông lốc'}..remove('loai'),
            ],
          },
        },
      );
      phone(tester);
      await pumpApp(tester, env);
      expect(find.byType(EmergencyAlertPage), findsNothing);
      expect(find.byType(WarningAlertDialog), findsOneWidget);
      expect(find.text('Cảnh báo thiên tai cấp 3'), findsOneWidget);
      expect(find.text('Dông lốc · Thôn Vũ Loan'), findsOneWidget);
      // Vị trí đổi khi hộp đang mở: không chồng hộp thứ hai.
      env.location.moveTo(north(p121, 140));
      await tester.pumpAndSettle();
      expect(find.byType(WarningAlertDialog), findsOneWidget);
      expect(env.alarm.starts, [false]);

      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();
      expect(find.text('Bạn đang ở trong vùng cảnh báo'), findsOneWidget);
      expect(find.text('Nguy cơ sạt lở đất · Thôn Vũ Loan'), findsOneWidget);
      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();
      expect(find.byType(WarningAlertDialog), findsNothing);

      await pumpApp(tester, env, key: UniqueKey());
      expect(find.byType(WarningAlertDialog), findsNothing);
      expect(env.alarm.starts, [false, false]);
      expect(env.user.values[UserKey.warnedWarnings], [33, 31]);
    });

    testWidgets('hộp báo cấp 2: "Xem bản tin" mở bản tin', (tester) async {
      phone(tester);
      await pumpApp(tester, dangerEnv(overrides: level2()));
      await tester.tap(find.text('Xem bản tin'));
      await tester.pumpAndSettle();
      expect(find.byType(WarningAlertDialog), findsNothing);
      expect(find.text('Rời khỏi nhà sát taluy'), findsOneWidget);
    });

    testWidgets('chỉ có bản tin chung (rét hại) cấp 2 ở khu vực: không bật hộp báo, không kêu', (tester) async {
      final env = dangerEnv();
      phone(tester);
      await pumpApp(tester, env);
      expect(find.byType(WarningAlertDialog), findsNothing);
      expect(env.alarm.starts, isEmpty);
      // Dải cảnh báo trên Trang chủ: bản tin chung lấy tiêu đề làm tên.
      expect(find.text('Cảnh báo rét hại trên địa bàn xã Cường Lợi'), findsOneWidget);
    });

    Future<List<Object?>> mockLauncher(WidgetTester tester) async {
      final launched = <Object?>[];
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        launched.add(call.arguments);
        return true;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
      return launched;
    }

    testWidgets('cấp 3 và trong vùng điểm sạt lở: màn khẩn, âm báo lặp; "Tắt âm báo", "Tôi đã an toàn"', (
      tester,
    ) async {
      final env = dangerEnv(overrides: level3());
      phone(tester);
      await pumpApp(tester, env);
      expect(find.byType(EmergencyAlertPage), findsOneWidget);
      expect(find.text('Cấp 3 - Rất cao'), findsOneWidget);
      expect(find.text('Bạn đang cách điểm sạt lở #121 khoảng 150 m'), findsOneWidget);
      expect(find.text('3. Theo dõi loa xã'), findsOneWidget);
      expect(find.text('4. Chuẩn bị đèn pin'), findsNothing); // tối đa 3 việc
      expect(env.alarm.starts, [true]);
      expect(env.alarm.sounding, isTrue);

      await tester.tap(find.text('Tắt âm báo'));
      await tester.pumpAndSettle();
      expect(env.alarm.sounding, isFalse);
      expect(find.text('Đã tắt âm báo'), findsOneWidget);

      await tester.tap(find.text('Tôi đã an toàn'));
      await tester.pumpAndSettle();
      expect(find.byType(EmergencyAlertPage), findsNothing);
      expect(find.text('Bạn đang ở gần điểm sạt lở #121'), findsOneWidget); // vẫn còn dải nhắc

      await pumpApp(tester, env, key: UniqueKey()); // mở lại app trong 6 giờ
      expect(find.byType(EmergencyAlertPage), findsNothing);
    });

    testWidgets('màn khẩn: âm báo tự tắt sau 60 giây; "Gọi 112" mở trình gọi; chỉ đường tới khu sơ tán gần nhất', (
      tester,
    ) async {
      final launched = await mockLauncher(tester);
      final env = dangerEnv(overrides: level3());
      phone(tester);
      await pumpApp(tester, env);
      expect(env.alarm.sounding, isTrue);
      await tester.pump(const Duration(seconds: 59));
      expect(env.alarm.sounding, isTrue);
      await tester.pump(const Duration(seconds: 1));
      expect(env.alarm.sounding, isFalse);
      expect(find.text('Đã tắt âm báo'), findsOneWidget);

      await tester.tap(find.text('Gọi 112'));
      await tester.pumpAndSettle();
      expect(launched.toString(), contains('tel:112'));

      await tester.tap(find.text('Chỉ đường tới khu sơ tán gần nhất'));
      await tester.pumpAndSettle();
      expect(launched.last.toString(), contains('google.com/maps/dir'));
    });

    testWidgets('bấm nút bất kỳ là tắt âm báo', (tester) async {
      await mockLauncher(tester);
      final env = dangerEnv(overrides: level3());
      phone(tester);
      await pumpApp(tester, env);
      await tester.tap(find.text('Gọi 112'));
      await tester.pumpAndSettle();
      expect(env.alarm.sounding, isFalse);
      expect(env.alarm.stops, greaterThan(0));
    });

    testWidgets('màn khẩn ở cỡ chữ 200% không vỡ bố cục', (tester) async {
      final env = dangerEnv(overrides: level3());
      phone(tester, scale: 2);
      await pumpApp(tester, env);
      expect(find.byType(EmergencyAlertPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Nút ghim ở đáy: thấy và bấm được ngay, không phải cuộn.
      for (final b in ['Gọi 112', 'Chỉ đường tới khu sơ tán gần nhất', 'Tắt âm báo', 'Tôi đã an toàn']) {
        expect(find.text(b).hitTestable(), findsOneWidget, reason: b);
      }
      await tester.tap(find.text('Tôi đã an toàn'));
      await tester.pumpAndSettle();
    });

    testWidgets('đường dẫn màn khẩn không mở thẳng được (thiếu trạng thái thì về Trang chủ)', (tester) async {
      phone(tester);
      await pumpApp(tester, TestEnv());
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(emergencyAlertPath);
      await tester.pumpAndSettle();
      expect(find.byType(EmergencyAlertPage), findsNothing);
      expect(find.text('Tình hình hôm nay'), findsOneWidget);
    });
  });
}
