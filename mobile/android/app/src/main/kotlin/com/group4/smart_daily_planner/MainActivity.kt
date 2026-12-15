package com.group4.smart_daily_planner

import android.content.ActivityNotFoundException
import android.content.Intent
import android.location.Geocoder
import java.util.concurrent.Executors
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val geocoding = Executors.newSingleThreadExecutor()

    override fun onDestroy() {
        geocoding.shutdownNow()
        super.onDestroy()
    }

    @Suppress("DEPRECATION")
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smartplan/location")
            .setMethodCallHandler { call, result ->
                if (call.method != "placeName") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val lat = call.argument<Double>("latitude")
                val lon = call.argument<Double>("longitude")
                if (lat == null || lon == null || !Geocoder.isPresent()) {
                    result.success(null)
                    return@setMethodCallHandler
                }
                geocoding.execute {
                    val places = try {
                        Geocoder(applicationContext).getFromLocation(lat, lon, 4)?.map {
                            listOf(it.featureName, it.premises, it.getAddressLine(0), it.thoroughfare, it.locality)
                        }
                    } catch (_: Exception) {
                        null
                    }
                    runOnUiThread { result.success(places) }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smartplan/mail")
            .setMethodCallHandler { call, result ->
                if (call.method != "openInbox") {
                    result.notImplemented()
                } else {
                    try {
                        startActivity(Intent.makeMainSelectorActivity(Intent.ACTION_MAIN, Intent.CATEGORY_APP_EMAIL))
                        result.success(true)
                    } catch (_: ActivityNotFoundException) {
                        result.success(false)
                    }
                }
            }
    }
}
