package kr.picnique.smartring.picnique_rosary_healthcare_smartring

import android.app.Activity
import android.companion.AssociationRequest
import android.companion.BluetoothDeviceFilter
import android.companion.CompanionDeviceManager
import android.content.IntentSender
import android.os.Build
import android.util.Log
import java.util.concurrent.Executor
import java.util.regex.Pattern

/**
 * Companion Device association for bonded smart ring.
 * Prefer this over always-on Foreground Service for ambient BLE sync.
 *
 * Call [associate] after user pairs a ring. System may grant background
 * BLE privileges without keeping a sticky FGS forever.
 */
object CompanionDeviceRegistrar {
    private const val TAG = "CompanionDevice"

    fun associate(
        activity: Activity,
        namePrefix: String = "R0",
        onAssociation: ((String?) -> Unit)? = null,
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            onAssociation?.invoke(null)
            return
        }

        val deviceFilter = BluetoothDeviceFilter.Builder()
            .setNamePattern(Pattern.compile(".*$namePrefix.*", Pattern.CASE_INSENSITIVE))
            .build()

        val pairingRequest = AssociationRequest.Builder()
            .addDeviceFilter(deviceFilter)
            .setSingleDevice(true)
            .build()

        val cdm = activity.getSystemService(CompanionDeviceManager::class.java)
        val executor = Executor { it.run() }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            cdm.associate(
                pairingRequest,
                executor,
                object : CompanionDeviceManager.Callback() {
                    override fun onAssociationPending(intentSender: IntentSender) {
                        try {
                            activity.startIntentSenderForResult(
                                intentSender,
                                9911,
                                null,
                                0,
                                0,
                                0,
                            )
                        } catch (t: Throwable) {
                            Log.w(TAG, "startIntentSender failed", t)
                            onAssociation?.invoke(null)
                        }
                    }

                    override fun onAssociationCreated(
                        associationInfo: android.companion.AssociationInfo,
                    ) {
                        Log.i(TAG, "associated id=${associationInfo.id}")
                        onAssociation?.invoke(associationInfo.displayName?.toString())
                    }

                    override fun onFailure(error: CharSequence?) {
                        Log.w(TAG, "associate failed: $error")
                        onAssociation?.invoke(null)
                    }
                },
            )
        } else {
            @Suppress("DEPRECATION")
            cdm.associate(
                pairingRequest,
                object : CompanionDeviceManager.Callback() {
                    @Deprecated("Deprecated in Java")
                    override fun onDeviceFound(chooserLauncher: IntentSender) {
                        try {
                            activity.startIntentSenderForResult(
                                chooserLauncher,
                                9911,
                                null,
                                0,
                                0,
                                0,
                            )
                        } catch (t: Throwable) {
                            Log.w(TAG, "startIntentSender failed", t)
                            onAssociation?.invoke(null)
                        }
                    }

                    override fun onFailure(error: CharSequence?) {
                        Log.w(TAG, "associate failed: $error")
                        onAssociation?.invoke(null)
                    }
                },
                null,
            )
        }
    }
}
