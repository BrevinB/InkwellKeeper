package co.brevinb.inkwellkeeper.ui.storage

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp
import co.brevinb.inkwellkeeper.storage.BinderLayout
import co.brevinb.inkwellkeeper.ui.components.MenuPickerRow

/** Chooses the pocket a bulk add or auto-fill starts from; null means the first empty one. */
@Composable
fun StartPocketPicker(layout: BinderLayout, start: Int?, onChange: (Int?) -> Unit) {
    val position = start?.let { layout.position(it) }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        MenuPickerRow(
            "Start at",
            listOf<Int?>(null) + (0 until layout.pageCount),
            position?.first,
            { page -> onChange(page?.let { layout.slot(it, 0) }) },
            { page -> page?.let { "Page ${it + 1}" } ?: "First empty pocket" },
        )
        if (position != null) {
            MenuPickerRow(
                "Pocket",
                (0 until layout.pocketsPerPage).toList(),
                position.second,
                { onChange(layout.slot(position.first, it)) },
                { "Pocket ${it + 1}" },
            )
        }
    }
}
