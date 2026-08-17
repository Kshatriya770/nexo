package dev.nexo.nexo_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.net.wifi.WifiManager
import android.os.Build
import android.os.IBinder
import android.util.Log

/**
 * Keeps Nexo discoverable and reachable while the app is not in the foreground.
 *
 * ## Why this service has to exist
 *
 * Since T-extension 7 the system acquires the Wi-Fi multicast lock for
 * `NsdManager` on the app's behalf — but only while the app's UID is at
 * `IMPORTANCE_FOREGROUND` or better. Below that the lock is released, hardware
 * multicast filtering resumes, and every NSD request stops receiving traffic,
 * **including our own `registerService`**. There is no callback: the
 * registration stays nominally active while being functionally dead.
 *
 * Separately, if all of an app's processes are frozen — which happens roughly
 * ten seconds after entering the cached state — the system terminates its active
 * TCP sockets. An active foreground service is what keeps Nexo out of that
 * state.
 *
 * ## What this service is not
 *
 * It does **not** own the transport. Sockets, TLS, discovery control and
 * transfer logic all live in Dart, because background isolates cannot receive
 * unsolicited platform messages (flutter/flutter#119207) and so Kotlin cannot
 * push events into a worker isolate. Kotlin's job is the multicast lock, the
 * service lifecycle, and the notification — nothing else.
 *
 * See docs/architecture/android-platform-architecture.md §1–§4.
 */
class NexoTransportService : Service() {

    private var multicastLock: WifiManager.MulticastLock? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannels()
        acquireMulticastLock()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(NOTIFICATION_ID, buildNotification())
        // The Dart side owns the transfer state and resumes from the durable
        // byte count, so there is nothing worth redelivering an Intent for.
        return START_STICKY
    }

    /**
     * Defensive only. `connectedDevice` has no timeout; this exists so that if
     * the service type is ever changed to one that does, the failure is a clean
     * stop rather than a process kill.
     */
    override fun onTimeout(startId: Int, fgsType: Int) {
        Log.w(TAG, "Foreground service timed out; stopping cleanly")
        stopSelf()
    }

    override fun onDestroy() {
        releaseMulticastLock()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    /**
     * Raw-socket multicast still needs this lock, and **Dart cannot take it** —
     * it requires CHANGE_WIFI_MULTICAST_STATE and a Kotlin call. This is the
     * likely reason pure-Dart mDNS has never worked on Android (ADR-007).
     */
    private fun acquireMulticastLock() {
        if (multicastLock != null) return
        try {
            val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
            multicastLock = wifi.createMulticastLock(MULTICAST_LOCK_TAG).apply {
                setReferenceCounted(false)
                acquire()
            }
        } catch (e: Exception) {
            // Losing the lock degrades discovery; it does not stop transfers to
            // a peer whose address is already known. Never fail the service.
            Log.w(TAG, "Could not acquire the multicast lock", e)
        }
    }

    private fun releaseMulticastLock() {
        try {
            multicastLock?.takeIf { it.isHeld }?.release()
        } catch (e: Exception) {
            Log.w(TAG, "Could not release the multicast lock", e)
        } finally {
            multicastLock = null
        }
    }

    /**
     * Both channels are created together on first run.
     *
     * Notification channels are **immutable after creation** — importance cannot
     * be changed later without orphaning the user's settings under a new id — so
     * getting them right on day one is the only chance.
     */
    private fun createNotificationChannels() {
        val manager = getSystemService(NotificationManager::class.java) ?: return

        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_PROGRESS,
                "Transfer progress",
                // LOW: the persistent foreground notification must be silent.
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Shows that Nexo is reachable by your other devices."
                setShowBadge(false)
            },
        )

        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_COMPLETE,
                "Transfer complete",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "Tells you when a transfer has finished."
            },
        )
    }

    private fun buildNotification(): Notification {
        val openApp = packageManager.getLaunchIntentForPackage(packageName)?.let {
            android.app.PendingIntent.getActivity(
                this,
                0,
                it,
                android.app.PendingIntent.FLAG_IMMUTABLE,
            )
        }

        return Notification.Builder(this, CHANNEL_PROGRESS)
            .setContentTitle("Nexo is connected")
            .setContentText("Your other devices can reach this one.")
            .setSmallIcon(android.R.drawable.stat_sys_upload)
            .setOngoing(true)
            .apply { openApp?.let { setContentIntent(it) } }
            .build()
    }

    companion object {
        private const val TAG = "NexoTransportService"
        private const val NOTIFICATION_ID = 1
        private const val MULTICAST_LOCK_TAG = "nexo-mdns"

        const val CHANNEL_PROGRESS = "transfer_progress"
        const val CHANNEL_COMPLETE = "transfer_complete"

        /**
         * Started directly rather than through WorkManager: Google's own
         * documentation states that long-running workers exhaust the job quota
         * on Android 16 and advises launching the foreground service directly.
         */
        fun start(context: Context) {
            val intent = Intent(context, NexoTransportService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, NexoTransportService::class.java))
        }
    }
}
