package vn.edu.girc.pcttcuongloi

import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.Ringtone
import android.media.RingtoneManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var ringtone: Ringtone? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        // Màn Bản đồ hỏi trước khi tạo Google Maps: thiếu khoá thì báo rõ thay vì hiện bản đồ trắng.
        MethodChannel(messenger, "pcttcuongloi/config").setMethodCallHandler { call, result ->
            when (call.method) {
                "hasMapsKey" -> {
                    @Suppress("DEPRECATION")
                    val meta = packageManager.getApplicationInfo(packageName, PackageManager.GET_META_DATA).metaData
                    result.success(!meta?.getString("com.google.android.geo.API_KEY").isNullOrBlank())
                }
                else -> result.notImplemented()
            }
        }
        // Âm báo và rung của cảnh báo vùng nguy hiểm (chỉ khi app đang mở). Dart giới hạn 60 giây rồi gọi "stop".
        MethodChannel(messenger, "pcttcuongloi/bao-dong").setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    startAlarm(call.argument<Boolean>("lap") == true)
                    result.success(null)
                }
                "stop" -> {
                    stopAlarm()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /// [loop]: âm báo động lặp kèm rung lặp (màn khẩn); không thì một tiếng thông báo và một lần rung.
    private fun startAlarm(loop: Boolean) {
        stopAlarm()
        val type = if (loop) RingtoneManager.TYPE_ALARM else RingtoneManager.TYPE_NOTIFICATION
        val uri = RingtoneManager.getDefaultUri(type) ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        ringtone = uri?.let { RingtoneManager.getRingtone(this, it) }?.apply {
            audioAttributes = AudioAttributes.Builder()
                .setUsage(if (loop) AudioAttributes.USAGE_ALARM else AudioAttributes.USAGE_NOTIFICATION_EVENT)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            // Android 8 trở xuống không lặp được Ringtone: chuông báo thức mặc định thường đủ dài.
            if (loop && Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) isLooping = true
            play()
        }
        val pattern = longArrayOf(0, 800, 400, 800)
        val repeat = if (loop) 0 else -1
        val v = vibrator()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            v.vibrate(VibrationEffect.createWaveform(pattern, repeat))
        } else {
            @Suppress("DEPRECATION")
            v.vibrate(pattern, repeat)
        }
    }

    private fun stopAlarm() {
        ringtone?.stop()
        ringtone = null
        vibrator().cancel()
    }

    private fun vibrator(): Vibrator =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }

    override fun onDestroy() {
        stopAlarm()
        super.onDestroy()
    }
}
