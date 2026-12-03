package kr.picnique.smartring.picnique_rosary_healthcare_smartring

import android.content.Context

/** Flutter SharedPreferences와 동기화되는 백그라운드 알림 설정. */
object RingBackgroundAlertPrefs {
    private const val PREFS = "FlutterSharedPreferences"
    private const val ENABLED_KEY = "flutter.picnique.ring-alerts.opt-in.v2"

    /** 설정값이 없으면 알림을 보내지 않는다. */
    fun isBatteryLowAlertEnabled(context: Context): Boolean {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.contains(ENABLED_KEY)) return false
        return prefs.getBoolean(ENABLED_KEY, false)
    }
}
