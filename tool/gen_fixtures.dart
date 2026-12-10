// Sinh lib/core/network/fixtures.g.dart từ assets/fixtures/*.json.
// Chạy lại mỗi khi sửa dữ liệu giả: dart run tool/gen_fixtures.dart
//
// Dữ liệu giả nằm trong mã Dart thay vì asset, vì Flutter không có cách bỏ asset theo chế độ build.
// Mã chỉ được gọi khi kDebugMode, nên bản release tự loại bỏ khi biên dịch.
import 'dart:io';

const fixturesDir = 'assets/fixtures';
const outputPath = 'lib/core/network/fixtures.g.dart';

String generateFixtures() {
  final files = Directory(fixturesDir).listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final b = StringBuffer()
    ..writeln('// Tệp sinh tự động bởi tool/gen_fixtures.dart từ $fixturesDir. Không sửa tay.')
    ..writeln()
    ..writeln('const fixtureFiles = <String, String>{');
  for (final f in files) {
    final name = f.uri.pathSegments.last.replaceAll('.json', '');
    final text = f.readAsStringSync();
    if (text.contains("'''")) throw StateError('$name chứa dấu \'\'\'');
    b.writeln("  '$name': r'''$text''',");
  }
  b.writeln('};');
  return b.toString();
}

void main() => File(outputPath).writeAsStringSync(generateFixtures());
