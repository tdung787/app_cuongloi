import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/providers.dart';
import '../../../core/data/user_store.dart';

/// Cỡ chữ nội dung bài (nút "Cỡ chữ" ở thanh dưới chi tiết tin), nhân với cỡ body-lg. Lưu trên máy.
const articleScales = [(1.0, 'Vừa'), (1.15, 'Lớn'), (1.3, 'Rất lớn')];

class ArticleScale extends AsyncNotifier<double> {
  static const _key = 'co_chu_bai';

  UserStore get _store => ref.read(userStoreProvider);

  @override
  Future<double> build() async {
    final settings = await _store.read(UserKey.settings);
    final v = settings is Map ? settings[_key] : null;
    return v is num ? v.toDouble() : articleScales.first.$1;
  }

  Future<void> select(double scale) async {
    state = AsyncData(scale);
    final settings = await _store.read(UserKey.settings);
    await _store.write(UserKey.settings, {if (settings is Map) ...settings, _key: scale});
  }
}

final articleScaleProvider = AsyncNotifierProvider<ArticleScale, double>(ArticleScale.new);
