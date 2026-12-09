package app.nopqueue.board

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Opens the board when the TV boots, so a waiting room screen needs nobody to start it.
 * Some TVs (Android 10+) block activity starts from the background unless the app is the
 * default launcher or has "display over other apps": then the board is opened from the launcher.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val launch = Intent(context, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        try {
            context.startActivity(launch)
        } catch (_: Exception) {
            // Background start refused by the system: nothing else to do.
        }
    }
}
