package co.brevinb.inkwellkeeper.ui.components

import android.content.Intent
import android.widget.Toast
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Flag
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.RadioButtonDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.core.net.toUri
import co.brevinb.inkwellkeeper.BuildConfig
import co.brevinb.inkwellkeeper.data.Analytics
import co.brevinb.inkwellkeeper.ui.theme.LorcanaGold

/** Where support and AI-report emails go (same inbox as the iOS app). */
const val SUPPORT_EMAIL = "brevbot2@gmail.com"

/** Why a user is reporting an AI response. */
enum class AIReportReason(val title: String) {
    INACCURATE("Wrong or misleading"),
    OFFENSIVE("Offensive or inappropriate"),
    HARMFUL("Harmful or unsafe"),
    OTHER("Something else"),
}

/** Builds the report email body: the reason, what was asked, and the AI's exact output. */
internal fun aiReportBody(feature: String, reason: AIReportReason, prompt: String?, response: String): String = buildString {
    appendLine("Reason: ${reason.title}")
    appendLine("Feature: $feature")
    appendLine("App: Android ${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})")
    appendLine()
    appendLine("Anything else you'd like to add:")
    appendLine()
    appendLine()
    if (!prompt.isNullOrBlank()) {
        appendLine("--- What was asked ---")
        appendLine(prompt.take(2_000))
        appendLine()
    }
    appendLine("--- AI response ---")
    append(response.take(6_000))
}

/**
 * "Report" link shown under AI-generated content. Google Play's generative-AI policy requires
 * users to be able to flag offensive or harmful AI output; reports arrive by email with the exact
 * response attached, so no extra backend is needed.
 */
@Composable
fun ReportAIResponseButton(feature: String, response: String, modifier: Modifier = Modifier, prompt: String? = null) {
    val context = LocalContext.current
    var open by remember { mutableStateOf(false) }
    var reason by remember { mutableStateOf(AIReportReason.INACCURATE) }

    TextButton(onClick = { open = true }, modifier = modifier) {
        Icon(Icons.Outlined.Flag, null, tint = Color.Gray, modifier = Modifier.size(14.dp))
        Text(" Report", style = MaterialTheme.typography.labelSmall, color = Color.Gray)
    }

    if (open) {
        AlertDialog(
            onDismissRequest = { open = false },
            title = { Text("Report this response") },
            text = {
                Column {
                    Text("What's wrong with it? Your report opens as an email with the response attached.", style = MaterialTheme.typography.bodySmall, color = Color.Gray)
                    AIReportReason.entries.forEach { r ->
                        ReasonRow(r == reason, r.title) { reason = r }
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    open = false
                    Analytics.send("ai.reported", mapOf("feature" to feature, "reason" to reason.name))
                    val mail = Intent(Intent.ACTION_SENDTO, "mailto:".toUri())
                        .putExtra(Intent.EXTRA_EMAIL, arrayOf(SUPPORT_EMAIL))
                        .putExtra(Intent.EXTRA_SUBJECT, "AI Response Report: $feature")
                        .putExtra(Intent.EXTRA_TEXT, aiReportBody(feature, reason, prompt, response))
                    runCatching { context.startActivity(mail) }.onFailure {
                        Toast.makeText(context, "No email app found. Please email $SUPPORT_EMAIL", Toast.LENGTH_LONG).show()
                    }
                }) { Text("Send Report", color = LorcanaGold) }
            },
            dismissButton = { TextButton(onClick = { open = false }) { Text("Cancel") } },
        )
    }
}

@Composable
private fun ReasonRow(selected: Boolean, label: String, onClick: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clickable(onClick = onClick).padding(vertical = 2.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        RadioButton(selected, onClick, colors = RadioButtonDefaults.colors(selectedColor = LorcanaGold))
        Text(label, color = Color.White)
    }
}
