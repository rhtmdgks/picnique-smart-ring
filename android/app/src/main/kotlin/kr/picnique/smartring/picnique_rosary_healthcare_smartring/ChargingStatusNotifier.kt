package kr.picnique.smartring.picnique_rosary_healthcare_smartring

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.os.Build
import android.os.SystemClock
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

/**
 * Smart-ring charging / measurement status surface:
 * - Android 16+ (API 36): ProgressStyle Live Update (promoted ongoing)
 * - Android 15-: [ChargingForegroundService] + ongoing notification
 *
 * Danger (abnormal biometric): first hit → IMPORTANCE_HIGH alert, then ongoing.
 * Do NOT use this FGS path for ambient BLE sync.
 */
object ChargingStatusNotifier {
    private const val TAG = "ChargingStatus"

    const val ONGOING_CHANNEL_ID = "ring_charging_live_update"
    const val DANGER_CHANNEL_ID = "ring_danger_alert"
    const val ONGOING_NOTIFICATION_ID = 2101
    const val DANGER_NOTIFICATION_ID = 2102

    const val ACTION_OPEN_APP = "kr.picnique.smartring.action.OPEN_APP"
    const val ACTION_STOP_CHARGING_TRACK = "kr.picnique.smartring.action.STOP_CHARGING_TRACK"
    const val ACTION_STOP_MEASUREMENT = "kr.picnique.smartring.action.STOP_MEASUREMENT"

    private const val PREF = "charging_status_notifier"
    private const val KEY_STARTED_ELAPSED = "started_elapsed_ms"
    private const val KEY_DANGER_FIRED = "danger_fired"

    private const val CHARGING_STATUS_TTL_MS = 15L * 60L * 1000L

    /** API 36 = Android 16 */
    private const val ANDROID_16 = 36

    data class Status(
        val battery: Int,
        val isCharging: Boolean,
        val isConnected: Boolean,
        val ringName: String = "스마트링",
        val measurementLabel: String? = null,
        val abnormalValue: String? = null,
        val showStopMeasurement: Boolean = false,
    )

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val mgr = context.getSystemService(NotificationManager::class.java)

        mgr.createNotificationChannel(
            NotificationChannel(
                ONGOING_CHANNEL_ID,
                "충전·측정 현황",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "스마트링 충전 진행 및 측정 상태를 표시합니다."
                setShowBadge(false)
            },
        )

        mgr.createNotificationChannel(
            NotificationChannel(
                DANGER_CHANNEL_ID,
                "위험 수치 경고",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "위험 수치 최초 감지 시 한 번 경고합니다."
                enableVibration(true)
            },
        )
    }

    fun sync(context: Context, status: Status) {
        ensureChannels(context)
        if (!status.isCharging && status.measurementLabel == null) {
            end(context)
            return
        }

        // Charging status is just an ongoing surface; Bluetooth work belongs
        // to the ring integration. Do not start a foreground service for this
        // notification (especially from an Android background callback).
        if (status.isCharging && status.measurementLabel == null) {
            val notifications = NotificationManagerCompat.from(context)
            if (!status.isConnected || status.battery !in 0..100 ||
                !notifications.areNotificationsEnabled()) {
                end(context)
                return
            }
            ensureSessionStart(context)
            if (Build.VERSION.SDK_INT >= ANDROID_16) {
                postLiveUpdate(context, status)
            } else {
                val manager = context.getSystemService(NotificationManager::class.java)
                manager.notify(ONGOING_NOTIFICATION_ID, buildLegacyOngoingNotification(context, status))
            }
            return
        }

        if (status.isCharging || status.measurementLabel != null) {
            ensureSessionStart(context)
        }

        status.abnormalValue?.let { maybeFireDangerAlert(context, it) }

        if (Build.VERSION.SDK_INT >= ANDROID_16) {
            postLiveUpdate(context, status)
            ChargingForegroundService.stop(context)
        } else {
            ChargingForegroundService.start(context, status)
        }
    }

    fun end(context: Context) {
        clearSession(context)
        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        mgr.cancel(ONGOING_NOTIFICATION_ID)
        ChargingForegroundService.stop(context)
    }

    fun buildOngoingNotification(context: Context, status: Status): Notification {
        return if (Build.VERSION.SDK_INT >= ANDROID_16) {
            buildLiveUpdateNotification(context, status)
        } else {
            buildLegacyOngoingNotification(context, status)
        }
    }

    private fun postLiveUpdate(context: Context, status: Status) {
        val mgr = context.getSystemService(NotificationManager::class.java)
        mgr.notify(ONGOING_NOTIFICATION_ID, buildLiveUpdateNotification(context, status))
        Log.i(TAG, "Live Update battery=${status.battery} connected=${status.isConnected}")
    }

    @Suppress("NewApi")
    private fun buildLiveUpdateNotification(context: Context, status: Status): Notification {
        val progress = status.battery.coerceIn(0, 100)
        val style = Notification.ProgressStyle()
            .setStyledByProgress(true)
            .setProgress(progress)
            .setProgressTrackerIcon(
                Icon.createWithResource(context, android.R.drawable.ic_lock_idle_charging),
            )
            .setProgressSegments(
                listOf(
                    Notification.ProgressStyle.Segment(100).setColor(0xFF4CAF50.toInt()),
                ),
            )

        val title = statusTitle(status)
        val builder = Notification.Builder(context, ONGOING_CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_data_bluetooth)
            .setContentTitle(title)
            .setContentText(contentText(context, status))
            .setStyle(style)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setContentIntent(openAppPendingIntent(context))
            .setShortCriticalText("${progress}%")
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setWhen(sessionWallClockMs(context))
            .addAction(openAppAction(context))
            .addAction(stopTrackAction(context))

        if (status.isCharging && status.measurementLabel == null) {
            builder.setTimeoutAfter(CHARGING_STATUS_TTL_MS)
        }

        if (status.showStopMeasurement) {
            builder.addAction(stopMeasurementAction(context))
        }

        try {
            val method = Notification.Builder::class.java.getMethod(
                "setRequestPromotedOngoing",
                Boolean::class.javaPrimitiveType,
            )
            method.invoke(builder, true)
        } catch (_: Throwable) {
            builder.extras.putBoolean("android.requestPromotedOngoing", true)
        }

        return builder.build()
    }

    private fun buildLegacyOngoingNotification(context: Context, status: Status): Notification {
        val builder = NotificationCompat.Builder(context, ONGOING_CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_data_bluetooth)
            .setContentTitle(statusTitle(status))
            .setContentText(contentText(context, status))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setContentIntent(openAppPendingIntent(context))
            .setUsesChronometer(true)
            .setWhen(sessionWallClockMs(context))
            .setProgress(100, status.battery.coerceIn(0, 100), !status.isCharging)
            .addAction(
                android.R.drawable.ic_menu_view,
                "앱 열기",
                openAppPendingIntent(context),
            )
            .addAction(
                android.R.drawable.ic_menu_close_clear_cancel,
                "표시 종료",
                stopTrackPendingIntent(context),
            )

        if (status.isCharging && status.measurementLabel == null) {
            builder.setTimeoutAfter(CHARGING_STATUS_TTL_MS)
        }

        if (status.showStopMeasurement) {
            builder.addAction(
                android.R.drawable.ic_menu_close_clear_cancel,
                "측정 종료",
                stopMeasurementPendingIntent(context),
            )
        }

        return builder.build()
    }

    private fun statusTitle(status: Status): String {
        return when {
            status.measurementLabel != null && status.isCharging ->
                "${status.ringName} · 충전·측정"
            status.measurementLabel != null ->
                "${status.ringName} · ${status.measurementLabel}"
            else -> "${status.ringName} 충전 중 · ${status.battery}%"
        }
    }

    private fun contentText(context: Context, status: Status): String {
        val parts = mutableListOf<String>()
        if (status.isCharging) parts.add("배터리 ${status.battery}%")
        parts.add(elapsedLabel(context))
        parts.add(if (status.isConnected) "연결됨" else "연결 끊김")
        status.abnormalValue?.let { parts.add("이상 $it") }
        status.measurementLabel?.let { parts.add(it) }
        return parts.joinToString(" · ")
    }

    private fun maybeFireDangerAlert(context: Context, abnormal: String) {
        val prefs = context.getSharedPreferences(PREF, Context.MODE_PRIVATE)
        if (prefs.getBoolean(KEY_DANGER_FIRED, false)) return

        val mgr = context.getSystemService(NotificationManager::class.java)
        val n = NotificationCompat.Builder(context, DANGER_CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_warning)
            .setContentTitle("스마트링 이상 수치")
            .setContentText(abnormal)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setAutoCancel(true)
            .setContentIntent(openAppPendingIntent(context))
            .build()
        mgr.notify(DANGER_NOTIFICATION_ID, n)
        prefs.edit().putBoolean(KEY_DANGER_FIRED, true).apply()
        Log.w(TAG, "Danger HIGH alert fired: $abnormal")
    }

    private fun ensureSessionStart(context: Context) {
        val prefs = context.getSharedPreferences(PREF, Context.MODE_PRIVATE)
        if (!prefs.contains(KEY_STARTED_ELAPSED)) {
            prefs.edit()
                .putLong(KEY_STARTED_ELAPSED, SystemClock.elapsedRealtime())
                .putBoolean(KEY_DANGER_FIRED, false)
                .apply()
        }
    }

    private fun clearSession(context: Context) {
        context.getSharedPreferences(PREF, Context.MODE_PRIVATE).edit().clear().apply()
    }

    private fun sessionWallClockMs(context: Context): Long {
        val prefs = context.getSharedPreferences(PREF, Context.MODE_PRIVATE)
        val startedElapsed = prefs.getLong(KEY_STARTED_ELAPSED, SystemClock.elapsedRealtime())
        val delta = SystemClock.elapsedRealtime() - startedElapsed
        return System.currentTimeMillis() - delta
    }

    private fun elapsedLabel(context: Context): String {
        val prefs = context.getSharedPreferences(PREF, Context.MODE_PRIVATE)
        val started = prefs.getLong(KEY_STARTED_ELAPSED, SystemClock.elapsedRealtime())
        val sec = ((SystemClock.elapsedRealtime() - started) / 1000).toInt().coerceAtLeast(0)
        val h = sec / 3600
        val m = (sec % 3600) / 60
        return if (h > 0) "${h}시간 ${m}분" else "${m}분 경과"
    }

    private fun openAppPendingIntent(context: Context): PendingIntent {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent(context, MainActivity::class.java)
        intent.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun stopTrackPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, ChargingActionReceiver::class.java)
            .setAction(ACTION_STOP_CHARGING_TRACK)
        return PendingIntent.getBroadcast(
            context,
            1,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun stopMeasurementPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, ChargingActionReceiver::class.java)
            .setAction(ACTION_STOP_MEASUREMENT)
        return PendingIntent.getBroadcast(
            context,
            2,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun openAppAction(context: Context): Notification.Action {
        return Notification.Action.Builder(
            Icon.createWithResource(context, android.R.drawable.ic_menu_view),
            "앱 열기",
            openAppPendingIntent(context),
        ).build()
    }

    private fun stopTrackAction(context: Context): Notification.Action {
        return Notification.Action.Builder(
            Icon.createWithResource(context, android.R.drawable.ic_menu_close_clear_cancel),
            "표시 종료",
            stopTrackPendingIntent(context),
        ).build()
    }

    private fun stopMeasurementAction(context: Context): Notification.Action {
        return Notification.Action.Builder(
            Icon.createWithResource(context, android.R.drawable.ic_menu_close_clear_cancel),
            "측정 종료",
            stopMeasurementPendingIntent(context),
        ).build()
    }
}

/** Handles Live Update / ongoing notification action buttons. */
class ChargingActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        when (intent?.action) {
            ChargingStatusNotifier.ACTION_STOP_CHARGING_TRACK -> {
                ChargingStatusNotifier.end(context)
            }
            ChargingStatusNotifier.ACTION_STOP_MEASUREMENT -> {
                val launch = Intent(context, MainActivity::class.java).apply {
                    action = ChargingStatusNotifier.ACTION_STOP_MEASUREMENT
                    addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(launch)
            }
            ChargingStatusNotifier.ACTION_OPEN_APP -> {
                val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
                if (launch != null) {
                    launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    context.startActivity(launch)
                }
            }
        }
    }
}

/**
 * Android 15- only: FGS hosting ongoing charging notification.
 * Not for ambient BLE sync — charging / active measurement only.
 */
class ChargingForegroundService : android.app.Service() {
    companion object {
        private const val EXTRA_BATTERY = "battery"
        private const val EXTRA_CHARGING = "charging"
        private const val EXTRA_CONNECTED = "connected"
        private const val EXTRA_NAME = "ringName"
        private const val EXTRA_MEASUREMENT = "measurement"
        private const val EXTRA_ABNORMAL = "abnormal"
        private const val EXTRA_STOP_MEAS = "stopMeas"

        fun start(context: Context, status: ChargingStatusNotifier.Status) {
            val intent = Intent(context, ChargingForegroundService::class.java).apply {
                putExtra(EXTRA_BATTERY, status.battery)
                putExtra(EXTRA_CHARGING, status.isCharging)
                putExtra(EXTRA_CONNECTED, status.isConnected)
                putExtra(EXTRA_NAME, status.ringName)
                putExtra(EXTRA_MEASUREMENT, status.measurementLabel)
                putExtra(EXTRA_ABNORMAL, status.abnormalValue)
                putExtra(EXTRA_STOP_MEAS, status.showStopMeasurement)
            }
            ContextCompat.startForegroundService(context, intent)
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, ChargingForegroundService::class.java))
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ChargingStatusNotifier.ensureChannels(this)
        val status = ChargingStatusNotifier.Status(
            battery = intent?.getIntExtra(EXTRA_BATTERY, 0) ?: 0,
            isCharging = intent?.getBooleanExtra(EXTRA_CHARGING, true) ?: true,
            isConnected = intent?.getBooleanExtra(EXTRA_CONNECTED, true) ?: true,
            ringName = intent?.getStringExtra(EXTRA_NAME) ?: "스마트링",
            measurementLabel = intent?.getStringExtra(EXTRA_MEASUREMENT),
            abnormalValue = intent?.getStringExtra(EXTRA_ABNORMAL),
            showStopMeasurement = intent?.getBooleanExtra(EXTRA_STOP_MEAS, false) ?: false,
        )
        val notification = ChargingStatusNotifier.buildOngoingNotification(this, status)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                ChargingStatusNotifier.ONGOING_NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE,
            )
        } else {
            startForeground(ChargingStatusNotifier.ONGOING_NOTIFICATION_ID, notification)
        }
        return START_STICKY
    }

    override fun onBind(intent: Intent?) = null
}
