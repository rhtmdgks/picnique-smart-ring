package kr.picnique.smartring.picnique_rosary_healthcare_smartring

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * Boot completed — do NOT restart always-on FGS.
 * Ambient BLE sync should use Companion Device association + scheduled work.
 * Charging Live Update / FGS starts only when charging state is observed.
 */
class BootCompletedReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Intent.ACTION_BOOT_COMPLETED) return
        if (!RingBackgroundPrefs.isEnabled(context)) return
        Log.i(
            "BootCompleted",
            "keepalive prefs restored; skipping always-on FGS (use Companion Device / scheduled sync)",
        )
    }
}
