// Kiểm bản build không chứa dữ liệu giả: dart run tool/kiem_tra_ban_that.dart <tệp .apk hoặc .aab>
// Gói .aab còn phải có đủ 3 ABI, nếu thiếu thì CH Play không cho loại máy đó cài app.
// Tìm nội dung từng tệp assets/fixtures/*.json trong mã đã biên dịch (libapp.so) và trong danh sách tệp của gói.
// Chạy với bản thử nghiệm thì phải báo CÓ cả 8 tệp: đó là cách kiểm chính công cụ này.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'gen_fixtures.dart' show fixturesDir;

List<int> _unzip(List<String> args) {
  final r = Process.runSync('unzip', args, stdoutEncoding: null);
  if (r.exitCode != 0) throw ProcessException('unzip', args, '${r.stderr}', r.exitCode);
  return r.stdout as List<int>;
}

const _abis = ['armeabi-v7a', 'arm64-v8a', 'x86_64'];

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('Cách dùng: dart run tool/kiem_tra_ban_that.dart <tệp .apk hoặc .aab>');
    exit(64);
  }
  final names = const LineSplitter().convert(utf8.decode(_unzip(['-Z1', args.single])));
  final libs = names.where((n) => n.endsWith('/libapp.so')).toList();
  if (libs.isEmpty) {
    stderr.writeln('Không thấy libapp.so trong ${args.single}');
    exit(65);
  }
  bool has(String abi, String so) => names.any((n) => n.endsWith('lib/$abi/$so'));
  final abis = _abis.where((a) => has(a, 'libapp.so') && has(a, 'libflutter.so')).toList();
  final missing = args.single.endsWith('.aab') ? _abis.where((a) => !abis.contains(a)).toList() : const <String>[];
  stdout.writeln('ABI: ${abis.join(', ')}${missing.isEmpty ? '' : ' (THIẾU ${missing.join(', ')})'}');
  // Đổi byte sang ký tự một-một để tìm bằng String.contains.
  final code = [
    for (final l in libs) latin1.decode(_unzip(['-p', args.single, l])),
  ];
  var found = 0;
  final files = Directory(fixturesDir).listSync().whereType<File>().toList()..sort((a, b) => a.path.compareTo(b.path));
  for (final f in files) {
    final text = f.readAsStringSync();
    // Dart lưu chuỗi có chữ ngoài Latin-1 dạng UTF-16, chuỗi còn lại một byte mỗi chữ.
    final needle = text.codeUnits.any((c) => c > 0xff)
        ? latin1.decode(Uint16List.fromList(text.codeUnits).buffer.asUint8List())
        : text;
    final name = f.uri.pathSegments.last;
    final present = code.any((c) => c.contains(needle)) || names.any((n) => n.endsWith('/$name'));
    if (present) found++;
    stdout.writeln('${present ? 'CÓ   ' : 'không'}  $name');
  }
  if (missing.isNotEmpty) stdout.writeln('KHÔNG ĐẠT: gói .aab thiếu ABI ${missing.join(', ')}.');
  stdout.writeln(
    found == 0
        ? '${missing.isEmpty ? 'Đạt: k' : 'K'}hông có dữ liệu giả (${libs.join(', ')}).'
        : 'KHÔNG ĐẠT: có $found tệp dữ liệu giả.',
  );
  exit(found == 0 && missing.isEmpty ? 0 : 1);
}
