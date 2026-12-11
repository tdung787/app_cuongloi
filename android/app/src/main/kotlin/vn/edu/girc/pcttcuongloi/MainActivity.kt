package vn.edu.girc.pcttcuongloi

import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Màn Bản đồ hỏi trước khi tạo Google Maps: thiếu khoá thì báo rõ thay vì hiện bản đồ trắng.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pcttcuongloi/config").setMethodCallHandler { call, result ->
            when (call.method) {
                "hasMapsKey" -> {
                    @Suppress("DEPRECATION")
                    val meta = packageManager.getApplicationInfo(packageName, PackageManager.GET_META_DATA).metaData
                    result.success(!meta?.getString("com.google.android.geo.API_KEY").isNullOrBlank())
                }
                else -> result.notImplemented()
            }
        }
    }
}
