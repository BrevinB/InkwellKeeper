package co.brevinb.inkwellkeeper.ui.wishlist

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import co.brevinb.inkwellkeeper.data.Analytics
import co.brevinb.inkwellkeeper.data.SetsDataManager
import co.brevinb.inkwellkeeper.data.SpoilerSettings
import co.brevinb.inkwellkeeper.model.FranchiseWishlistPlanner
import co.brevinb.inkwellkeeper.ui.LocalApp
import co.brevinb.inkwellkeeper.ui.theme.LorcanaGold

/** "Add a Franchise…" on the Wishlist: pick a franchise and add all its cards at once. Mirrors iOS. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AddFranchiseSheet(onDismiss: () -> Unit) {
    val app = LocalApp.current
    val catalog = remember { SpoilerSettings.visibleCards(SetsDataManager.getAllCards()) }
    val counts = remember(catalog) { FranchiseWishlistPlanner.franchiseCounts(catalog, SetsDataManager::franchise) }
    var franchise by remember { mutableStateOf<String?>(null) }
    var options by remember { mutableStateOf(FranchiseWishlistPlanner.Options()) }
    val toAdd = franchise?.let {
        FranchiseWishlistPlanner.cardsToAdd(
            it, catalog, options,
            FranchiseWishlistPlanner.Lookups(SetsDataManager::franchise, app.collection::ownsAnyCopy, app.collection::isWishlisted),
        )
    }.orEmpty()

    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(Modifier.padding(horizontal = 20.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Text("Add a Franchise", style = MaterialTheme.typography.titleLarge)
            LazyColumn(Modifier.heightIn(max = 280.dp)) {
                items(counts, key = { it.first }) { (name, count) ->
                    Text(
                        "$name ($count)",
                        color = if (name == franchise) LorcanaGold else Color.Unspecified,
                        modifier = Modifier.fillMaxWidth().clickable { franchise = name }.padding(vertical = 10.dp),
                    )
                }
            }
            OptionRow("Skip cards I own", options.skipOwned) { options = options.copy(skipOwned = it) }
            OptionRow("Include Enchanted, Epic, Iconic & Promo", options.includeSpecialPrintings) { options = options.copy(includeSpecialPrintings = it) }
            Button(
                enabled = toAdd.isNotEmpty(),
                modifier = Modifier.fillMaxWidth().padding(bottom = 16.dp),
                onClick = {
                    val name = franchise ?: return@Button
                    app.collection.addToWishlist(toAdd)
                    Analytics.send(
                        "wishlist.franchiseAdded",
                        mapOf(
                            "franchise" to name, "count" to toAdd.size.toString(),
                            "includeSpecial" to options.includeSpecialPrintings.toString(), "skipOwned" to options.skipOwned.toString(),
                        ),
                    )
                    onDismiss()
                },
            ) { Text(if (franchise == null) "Choose a franchise" else "Add ${toAdd.size} cards") }
        }
    }
}

@Composable
private fun OptionRow(label: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(label, Modifier.weight(1f))
        Switch(checked = checked, onCheckedChange = onChange)
    }
}
