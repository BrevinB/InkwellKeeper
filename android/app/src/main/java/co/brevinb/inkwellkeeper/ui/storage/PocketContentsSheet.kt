package co.brevinb.inkwellkeeper.ui.storage

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import co.brevinb.inkwellkeeper.model.LorcanaCard
import co.brevinb.inkwellkeeper.storage.StorageContainer
import co.brevinb.inkwellkeeper.ui.LocalApp
import co.brevinb.inkwellkeeper.ui.components.CardImage
import co.brevinb.inkwellkeeper.ui.components.FormSection
import co.brevinb.inkwellkeeper.ui.components.FullScreenSheet
import co.brevinb.inkwellkeeper.ui.components.StepperRow
import co.brevinb.inkwellkeeper.ui.theme.LorcanaGold
import co.brevinb.inkwellkeeper.ui.theme.SystemColors

/**
 * What's in one binder pocket. Collectors who keep several copies in one pocket (say three
 * normals and a foil) set how many of each printing are in it here.
 *
 * [card] is the one the pocket held when opened, so its steppers stay put even if every copy
 * is taken out.
 */
@Composable
fun PocketContentsSheet(
    binder: StorageContainer,
    slot: Int,
    card: LorcanaCard,
    onShowDetails: () -> Unit,
    onMove: () -> Unit,
    onUpgrade: (() -> Unit)?,
    onDismiss: () -> Unit,
) {
    val app = LocalApp.current
    app.storage.revision
    val (page, pocket) = binder.binderLayout.position(slot)
    val isEmpty = app.storage.items(slot, binder).isEmpty()
    FullScreenSheet(title = "Pocket", onDismiss = onDismiss, dismissLabel = "Done") { padding ->
        Column(Modifier.padding(padding).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(20.dp)) {
            FormSection {
                Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
                    CardImage(card, Modifier.width(56.dp).clip(RoundedCornerShape(6.dp)))
                    Column {
                        Text(card.name, style = MaterialTheme.typography.titleMedium, color = Color.White)
                        Text("Page ${page + 1}, pocket ${pocket + 1}", style = MaterialTheme.typography.bodyMedium, color = Color.Gray)
                    }
                }
            }
            FormSection("In this pocket", footer = "Copies come from your unsorted cards, and go back to Unsorted when you take them out.") {
                for (printing in app.storage.stackPrintings(card, slot, binder)) {
                    val count = app.storage.stackCount(printing, slot, binder)
                    val unsorted = app.storage.unsortedQuantity(printing)
                    StepperRow(printing.variant.displayName, count, 0..(count + unsorted), onValueChange = { app.storage.setStackCount(it, printing, slot, binder) })
                    Text(if (unsorted == 0) "None unsorted" else "$unsorted more unsorted", style = MaterialTheme.typography.labelMedium, color = Color.Gray)
                }
            }
            FormSection {
                TextButton(onClick = onShowDetails) { Text("Card Details", color = LorcanaGold) }
                if (!isEmpty) {
                    TextButton(onClick = onMove) { Text("Move to Another Pocket", color = LorcanaGold) }
                    if (onUpgrade != null) TextButton(onClick = onUpgrade) { Text("Upgrade to Foil", color = LorcanaGold) }
                    TextButton(onClick = { app.storage.emptyPocket(slot, binder); onDismiss() }) { Text("Take All Out of Binder", color = SystemColors.red) }
                }
            }
        }
    }
}
