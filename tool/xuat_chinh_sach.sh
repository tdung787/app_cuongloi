#!/usr/bin/env bash
# Tạo docs/chinh-sach-rieng-tu.html (trang tĩnh tự chứa để đưa lên máy chủ) từ docs/chinh-sach-rieng-tu.md.
# Bỏ khung "Bản nháp" và hai phụ lục nội bộ (từ dòng "---" trở đi). Cần pandoc.
set -euo pipefail
cd "$(dirname "$0")/.."
src=docs/chinh-sach-rieng-tu.md
out=docs/chinh-sach-rieng-tu.html
body=$(sed '/^---$/,$d; /^>/d' "$src" | pandoc -f gfm -t html5 --wrap=none |
  sed -E 's/\[CẦN ĐIỀN: [^]]*\]/<mark>&<\/mark>/g; s/<table>/<div class="bang"><table>/; s/<\/table>/<\/table><\/div>/')
cat > "$out" <<HTML
<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Chính sách quyền riêng tư của app PCTT Cường Lợi</title>
<style>
:root { color-scheme: light; }
* { box-sizing: border-box; }
body { margin: 0; background: #fff; color: #1f2937; font: 17px/1.6 system-ui, -apple-system, "Segoe UI", Roboto, "Noto Sans", Arial, sans-serif; overflow-wrap: break-word; }
main { max-width: 44rem; margin: 0 auto; padding: 24px 16px 48px; }
h1 { font-size: 1.6rem; line-height: 1.3; margin: 0 0 1rem; color: #1f2a55; }
h2 { font-size: 1.2rem; line-height: 1.4; margin: 2rem 0 .5rem; color: #1f2a55; }
p, ul { margin: .75rem 0; }
ul { padding-left: 1.4rem; }
li { margin: .35rem 0; }
a { color: #1d4ed8; }
.bang { overflow-x: auto; margin: 1rem 0; }
table { border-collapse: collapse; width: 100%; font-size: .94rem; line-height: 1.5; }
th, td { border: 1px solid #d1d5db; padding: 8px 10px; text-align: left; vertical-align: top; }
th { background: #f3f4f6; }
mark { background: #fef08a; color: inherit; }
</style>
</head>
<body>
<main>
$body
</main>
</body>
</html>
HTML
echo "Đã tạo $out, còn $(grep -o 'CẦN ĐIỀN' "$out" | wc -l) chỗ cần điền."
