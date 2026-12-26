package co.brevinb.inkwellkeeper.data

import android.content.Context
import android.util.Log
import co.brevinb.inkwellkeeper.BuildConfig
import com.telemetrydeck.sdk.TelemetryDeck

/**
 * Event hook mirroring the iOS `Analytics.send`. Both apps report to the same TelemetryDeck app;
 * TelemetryDeck tags every signal with its platform, so iOS and Android can be compared or filtered.
 *
 * Keep event names and parameter keys identical to iOS (`Inkwell Keeper/Services/Analytics.swift`).
 * Never use a key from [RESERVED_KEYS]: TelemetryDeck silently drops them at ingestion.
 */
object Analytics {
    /** Same TelemetryDeck app ID as iOS (it's a public identifier, not a secret). */
    private const val APP_ID = "F297E779-0C2D-4BBB-837D-71EB70FC8F18"

    /** Parameter names TelemetryDeck reserves for signal fields; values sent under them are lost. */
    val RESERVED_KEYS = setOf("type", "appID", "clientUser", "sessionID")

    /** Call once from `Application.onCreate`. Debug builds are sent as test signals. */
    fun start(context: Context) {
        TelemetryDeck.start(
            context.applicationContext,
            TelemetryDeck.Builder()
                .appID(APP_ID)
                .testMode(BuildConfig.DEBUG)
                .showDebugLogs(BuildConfig.DEBUG),
        )
    }

    fun send(event: String, parameters: Map<String, String> = emptyMap()) {
        if (BuildConfig.DEBUG) Log.d("IWK-Analytics", if (parameters.isEmpty()) event else "$event $parameters")
        // No-op until start() has run (e.g. in unit tests).
        TelemetryDeck.signal(event, parameters)
    }
}
