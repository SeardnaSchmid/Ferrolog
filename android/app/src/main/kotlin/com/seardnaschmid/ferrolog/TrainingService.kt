package com.seardnaschmid.ferrolog

import android.app.Notification
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock

/// Runs while a training needs the rest timer or is using a Bluetooth heart-rate strap.
/// Shows the next set and the rest as a system countdown (no updates per second). It plays the rest's countdown beeps (30, 15, 3, 2, 1, 0
/// s; in the app too, which then drops its own) and at the end of the rest posts a separate alert
/// while the app is away.
/// Keeping the process alive this way is what makes the alert on time with the screen off.
class TrainingService : Service() {
    companion object {
        @Volatile var running = false

        /// When the current rest ends (ms since epoch), 0 without one.
        @Volatile var restEnd = 0L

        // A single notification for two independent reasons to keep the process alive.
        // All accesses are on Android's main thread (Activity channel and Service callbacks).
        private var instance: TrainingService? = null
        private var starting = false
        private var training: Bundle? = null
        private var pulse: Bundle? = null

        fun update(c: Context, args: Bundle) {
            val previous = training
            training = args
            try {
                refresh(c)
            } catch (e: RuntimeException) {
                training = previous
                throw e
            }
        }

        fun startPulse(c: Context, args: Bundle) {
            val previous = pulse
            pulse = args
            try {
                refresh(c)
            } catch (e: RuntimeException) {
                pulse = previous
                throw e
            }
        }

        fun stopTraining(c: Context) {
            training = null
            instance?.refreshForeground()
            Notify.manager(c).cancel(Notify.REST_ID)
        }

        fun stopPulse() {
            pulse = null
            instance?.refreshForeground()
        }

        private fun refresh(c: Context) {
            instance?.let {
                it.refreshForeground()
                return
            }
            if (starting) return
            // A rapid disconnect can clear both reasons before onStartCommand. Keep the
            // original start parameters so the pending service can promote itself and stop.
            val i = Intent(c, TrainingService::class.java)
                .putExtra("initialTraining", training)
                .putExtra("initialPulse", pulse)
            if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i) else c.startService(i)
            starting = true
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var args = Bundle()
    private var shownTraining: Bundle? = null
    private val restOver = Runnable { restOver() }
    /// The countdown before the end: seconds left and the beep (see RestSound).
    private val marks = listOf(30 to "twice", 15 to "twice", 3 to "last", 2 to "last", 1 to "last")
    private val countdown = marks.map { (s, kind) -> Runnable { signal(kind, s) } }
    /// The rest and the lowest mark already played, so an update with the same rest doesn't repeat it.
    private var beepedEnd = 0L
    private var beepedMark = Int.MAX_VALUE

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        starting = false
        instance = this
        if (training == null && pulse == null) {
            // Complete the Android foreground start handshake before honoring a queued stop.
            val initialTraining = intent?.getBundleExtra("initialTraining")
            val initialPulse = intent?.getBundleExtra("initialPulse")
            if (initialTraining != null || initialPulse != null) {
                showForeground(initialTraining, initialPulse)
            }
        }
        refreshForeground()
        return START_NOT_STICKY
    }

    private fun refreshForeground() {
        val timer = training
        val heartRate = pulse
        if (timer == null && heartRate == null) {
            handler.removeCallbacks(restOver)
            countdown.forEach(handler::removeCallbacks)
            running = false
            restEnd = 0L
            instance = null
            stopSelf()
            return
        }
        val timerChanged = shownTraining !== timer
        if (timerChanged) {
            shownTraining = timer
            args = timer ?: Bundle()
            if (timer != null) {
                Notify.channel(this, Notify.REST, args.getString("alertChannelName"))
                Notify.channel(this, Notify.REST_SILENT, args.getString("alertSilentChannelName"))
            }
            Notify.manager(this).cancel(Notify.REST_ID)
        }
        showForeground(timer, heartRate)
        if (!timerChanged) return
        handler.removeCallbacks(restOver)
        countdown.forEach(handler::removeCallbacks)
        val end = args.getLong("restEnd", 0)
        restEnd = end
        if (end > 0) {
            val left = end - System.currentTimeMillis()
            if (args.getBoolean("warning", true)) {
                marks.forEachIndexed { i, (s, _) ->
                    if (left > s * 1000L && (beepedEnd != end || s < beepedMark)) {
                        handler.postAtTime(countdown[i], SystemClock.uptimeMillis() + left - s * 1000L)
                    }
                }
            }
            if (left > 0) handler.postAtTime(restOver, SystemClock.uptimeMillis() + left) else restOver()
        }
    }

    private fun showForeground(timer: Bundle?, heartRate: Bundle?) {
        running = true
        Notify.channel(this, Notify.TRAINING, (timer ?: heartRate)?.getString("channelName"))
        val n = if (timer != null) notification(rest = true) else
            Notify.builder(this, Notify.TRAINING)
                .setContentTitle(heartRate?.getString("title"))
                .setContentText(heartRate?.getString("text"))
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .build()
        if (Build.VERSION.SDK_INT >= 29) {
            var type = 0
            if (timer != null && Build.VERSION.SDK_INT >= 34) {
                type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            }
            if (heartRate != null) type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE
            startForeground(Notify.TRAINING_ID, n, type)
        } else {
            startForeground(Notify.TRAINING_ID, n)
        }
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Swiping away the task ends its Flutter engine; leave the independent
        // native rest countdown alone but don't advertise BLE capture anymore.
        stopPulse()
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        if (instance === this) {
            instance = null
            training = null
            pulse = null
        }
        handler.removeCallbacks(restOver)
        countdown.forEach(handler::removeCallbacks)
        running = false
        restEnd = 0
        super.onDestroy()
    }

    /// The ongoing notification; [rest] false once the rest is over.
    private fun notification(rest: Boolean): Notification {
        val end = args.getLong("restEnd", 0)
        val counting = rest && end > System.currentTimeMillis()
        val paused = args.getString("pausedText")
        val text = args.getString("text") ?: ""
        val b = Notify.builder(this, Notify.TRAINING)
            .setContentTitle(args.getString("title"))
            .setContentText(
                when {
                    paused != null -> "$text · $paused"
                    !counting && end > 0 -> "$text · ${args.getString("overText")}"
                    else -> text
                }
            )
            .setSubText(args.getString("sub"))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
        if (counting) {
            b.setWhen(end).setShowWhen(true).setUsesChronometer(true)
            if (Build.VERSION.SDK_INT >= 24) b.setChronometerCountDown(true)
        } else {
            b.setShowWhen(false)
        }
        // Android 16: a Live Update, on the lock screen and as a chip in the status bar.
        // (The extra behind NotificationCompat.setRequestPromotedOngoing; older versions ignore it.)
        b.addExtras(Bundle().apply { putBoolean("android.requestPromotedOngoing", true) })
        return b.build()
    }

    private fun signal(kind: String, mark: Int) {
        if (!running) return
        beepedEnd = restEnd
        beepedMark = mark
        RestSound.play(this, kind, args.getBoolean("sound", true), args.getBoolean("vibrate", true))
    }

    private fun restOver() {
        if (!running) return
        Notify.manager(this).notify(Notify.TRAINING_ID, notification(rest = false))
        signal("end", 0)
        if (MainActivity.visible) return
        val sound = args.getBoolean("sound", true)
        val vibrate = args.getBoolean("vibrate", true)
        if (!sound && !vibrate) return
        // Without sound: a channel of its own that stays silent, the vibration comes from here, as in the app.
        val b = Notify.builder(this, Notify.REST_SILENT)
            .setContentTitle(args.getString("alertTitle"))
            .setContentText(args.getString("alertText"))
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
        if (Build.VERSION.SDK_INT >= 26) b.setTimeoutAfter(5 * 60 * 1000L)
        Notify.manager(this).notify(Notify.REST_ID, b.build())
    }
}
