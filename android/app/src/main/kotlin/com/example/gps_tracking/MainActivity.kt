package com.example.gps_tracking

import android.content.Context
import android.os.BatteryManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Registers the "com.example.gps_tracking/battery" MethodChannel so Flutter
 * can read battery information without any third-party packages.
 *
 * Methods exposed:
 *   getBatteryLevel  → Int    (0–100, or error if unavailable)
 *   getBatteryState  → String ("charging" | "discharging")
 */
class MainActivity : FlutterActivity() {

    private val BATTERY_CHANNEL = "com.example.gps_tracking/battery"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            BATTERY_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getBatteryLevel" -> {
                    val level = getBatteryLevel()
                    if (level >= 0) {
                        result.success(level)
                    } else {
                        result.error(
                            "UNAVAILABLE",
                            "Battery level could not be determined.",
                            null
                        )
                    }
                }
                "getBatteryState" -> {
                    result.success(getBatteryState())
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Returns battery charge level as 0–100, or -1 if unavailable. */
    private fun getBatteryLevel(): Int {
        return try {
            val bm = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
            bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        } catch (e: Exception) {
            -1
        }
    }

    /** Returns "charging" when connected to power, "discharging" otherwise. */
    private fun getBatteryState(): String {
        return try {
            val bm = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
            if (bm.isCharging) "charging" else "discharging"
        } catch (e: Exception) {
            "discharging"
        }
    }
}
