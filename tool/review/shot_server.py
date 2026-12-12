#!/usr/bin/env python3
"""Máy chủ nhỏ phía máy tính cho integration_test/review_test.dart.

App trong máy ảo nối tới cổng 8765 qua `adb reverse`, gửi từng dòng lệnh, chờ "ok" rồi mới làm tiếp.
Chạy lệnh adb ở máy tính được: chụp cả màn hình thật (cả Google Maps, hộp thoại hệ thống, thanh 3 nút),
đặt GPS, tắt mạng, đổi cỡ chữ, xoay màn, chạm nút của hộp thoại hệ thống.

    python3 tool/review/shot_server.py <thư mục ảnh>
"""
import os
import re
import socketserver
import subprocess
import sys
import threading
import time
import xml.etree.ElementTree as ET

ADB = os.environ.get('ADB', os.path.expanduser('~/Android/Sdk/platform-tools/adb'))
OUT = sys.argv[1] if len(sys.argv) > 1 else 'review/shots'
os.makedirs(OUT, exist_ok=True)
LOG = open(os.path.join(OUT, '_log.txt'), 'a', encoding='utf-8')


def log(msg):
    line = f'{time.strftime("%H:%M:%S")} {msg}'
    print(line, flush=True)
    LOG.write(line + '\n')
    LOG.flush()


def adb(*args, timeout=60):
    return subprocess.run([ADB, *args], capture_output=True, timeout=timeout)


GEO = {'pos': None}


def geo_loop():
    # Phát vị trí mỗi 2 giây như GPS thật: app chỉ nhận được vị trí khi có bản tin mới sau lúc được cấp quyền.
    while True:
        if GEO['pos']:
            adb('emu', 'geo', 'fix', *GEO['pos'])
        time.sleep(2)


def ui_nodes():
    adb('shell', 'uiautomator', 'dump', '/sdcard/ui.xml')
    xml = adb('exec-out', 'cat', '/sdcard/ui.xml').stdout.decode('utf-8', 'replace')
    try:
        return list(ET.fromstring(xml).iter('node'))
    except ET.ParseError:
        return []


def center(node):
    x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds')))
    return (x1 + x2) // 2, (y1 + y2) // 2


def tap_node(pred, tries=8):
    """Chạm nút đầu tiên của giao diện hệ thống thoả [pred]; chờ tối đa tries × 1 giây."""
    for _ in range(tries):
        for n in ui_nodes():
            if pred(n):
                x, y = center(n)
                adb('shell', 'input', 'tap', str(x), str(y))
                return True
        time.sleep(1)
    return False


def handle(cmd):
    op, _, arg = cmd.partition(' ')
    if op == 'shot':
        time.sleep(0.4)  # để khung hình cuối vẽ xong
        png = adb('exec-out', 'screencap', '-p').stdout
        with open(os.path.join(OUT, f'{arg}.png'), 'wb') as f:
            f.write(png)
        return 'ok'
    if op == 'geo':  # geo <lon> <lat>
        parts = arg.split()
        GEO['pos'] = parts[:2]
        adb('emu', 'geo', 'fix', *GEO['pos'])
        if len(parts) > 2:
            # geo <lon> <lat> <gói app>: GPS máy ảo chỉ chạy khi có app xin vị trí độ chính xác cao. Mở Google Maps
            # vài giây cho GPS có điểm mới (yêu cầu "trung bình" của app dùng lại điểm này), rồi quay lại app.
            lon, lat = GEO['pos']
            adb('shell', 'am', 'start', '-a', 'android.intent.action.VIEW', '-d', f'geo:{lat},{lon}',
                '-p', 'com.google.android.apps.maps')
            for _ in range(5):
                time.sleep(1.5)
                adb('emu', 'geo', 'fix', *GEO['pos'])
            adb('shell', 'monkey', '-p', parts[2], '-c', 'android.intent.category.LAUNCHER', '1')
            time.sleep(3)
        else:
            time.sleep(2.5)
        return 'ok'
    if op == 'net':  # net on|off
        state = 'enable' if arg == 'on' else 'disable'
        adb('shell', 'svc', 'wifi', state)
        adb('shell', 'svc', 'data', state)
        time.sleep(3)
        return 'ok'
    if op == 'font':  # font 2.0
        adb('shell', 'settings', 'put', 'system', 'font_scale', arg)
        time.sleep(2)
        return 'ok'
    if op == 'rotate':  # rotate 0|1
        adb('shell', 'settings', 'put', 'system', 'accelerometer_rotation', '0')
        adb('shell', 'settings', 'put', 'system', 'user_rotation', arg)
        time.sleep(2)
        return 'ok'
    if op == 'allow_location':  # hộp thoại quyền vị trí: "Trong khi dùng ứng dụng"
        ok = tap_node(lambda n: n.get('resource-id', '').endswith('permission_allow_foreground_only_button'))
        return 'ok' if ok else 'missing'
    if op == 'deny_permission':
        ok = tap_node(lambda n: n.get('resource-id', '').endswith('permission_deny_button'))
        return 'ok' if ok else 'missing'
    if op == 'allow_permission':  # thông báo, máy ảnh
        ok = tap_node(lambda n: n.get('resource-id', '').endswith(('permission_allow_button',
                                                                    'permission_allow_foreground_only_button')))
        return 'ok' if ok else 'missing'
    if op == 'pick_photo':  # chọn ảnh đầu tiên trong trình chọn ảnh của Android
        time.sleep(2)
        nodes = ui_nodes()
        with open(os.path.join(OUT, '_picker.xml'), 'w', encoding='utf-8') as f:
            f.write('\n'.join(f'{n.get("resource-id")}|{n.get("content-desc")}|{n.get("text")}|{n.get("bounds")}'
                              for n in nodes))
        thumbs = [n for n in nodes if 'icon_thumbnail' in n.get('resource-id', '')
                  or re.search(r'(Ảnh|Photo)', n.get('content-desc', '') or '')]
        if not thumbs:
            return 'missing'
        x, y = center(thumbs[0])
        adb('shell', 'input', 'tap', str(x), str(y))
        time.sleep(1)
        # Trình chọn nhiều ảnh có nút "Thêm"/"Add" ở đáy.
        tap_node(lambda n: (n.get('text') or '').strip() in ('Thêm', 'Thêm (1)', 'Add', 'Add (1)')
                 or (n.get('resource-id') or '').endswith('button_add'), tries=2)
        return 'ok'
    if op == 'resume':  # resume <gói>: ra màn hình chính rồi mở lại app (app nhận sự kiện quay lại)
        adb('shell', 'input', 'keyevent', '3')
        time.sleep(2)
        adb('shell', 'monkey', '-p', arg, '-c', 'android.intent.category.LAUNCHER', '1')
        time.sleep(3)
        return 'ok'
    if op == 'back':
        adb('shell', 'input', 'keyevent', '4')
        time.sleep(1)
        return 'ok'
    if op == 'log':
        return 'ok'
    return 'unknown'


class Handler(socketserver.StreamRequestHandler):
    def handle(self):
        for raw in self.rfile:
            cmd = raw.decode('utf-8').strip()
            if not cmd:
                continue
            try:
                res = handle(cmd)
            except Exception as e:  # noqa: BLE001 — báo về test, không làm chết máy chủ
                res = f'error {e}'
            log(f'{cmd} -> {res}')
            self.wfile.write((res + '\n').encode('utf-8'))
            self.wfile.flush()


class Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = True


if __name__ == '__main__':
    log(f'--- máy chủ chụp, thư mục {OUT}')
    threading.Thread(target=geo_loop, daemon=True).start()
    Server(('127.0.0.1', 8765), Handler).serve_forever()
