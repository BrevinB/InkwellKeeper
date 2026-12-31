package co.brevinb.inkwellkeeper.storage

import co.brevinb.inkwellkeeper.data.CollectedCard
import co.brevinb.inkwellkeeper.data.CollectionManager
import co.brevinb.inkwellkeeper.data.JsonFileStore
import co.brevinb.inkwellkeeper.model.CardRarity
import co.brevinb.inkwellkeeper.model.CardVariant
import co.brevinb.inkwellkeeper.model.LorcanaCard
import co.brevinb.inkwellkeeper.transfer.InkwellBackup
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.builtins.ListSerializer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/** Several copies of one card, normal and foil, sharing a pocket. Mirrors the iOS PocketStackTests. */
class PocketStackTest {
    private val scope = CoroutineScope(Job().apply { cancel() })
    private val collection = CollectionManager(JsonFileStore(File("unused"), ListSerializer(CollectedCard.serializer()), scope), scope)
    private val storage = StorageManager(JsonFileStore(File("unused"), StorageManager.serializer, scope), collection)

    private fun own(number: Int, copies: Int = 1, variant: CardVariant = CardVariant.NORMAL): LorcanaCard {
        val card = LorcanaCard(
            id = "T-$number-$variant", name = "Card $number", cost = 1, type = "Character", rarity = CardRarity.COMMON,
            setName = "Test", imageUrl = "", variant = variant, cardNumber = number, uniqueId = "T-$number",
        )
        collection.addCard(card, copies, bulkImport = true)
        collection.finalizeBulkImport()
        return card
    }

    private fun binder(name: String = "Binder") = storage.createContainer(name, StorageKind.BINDER) { it.sheetCount = 2 }

    @Test
    fun normalAndFoilShareOnePocketCappedAtUnsorted() {
        val binder = binder()
        val normal = own(1, copies = 3)
        val foil = own(1, variant = CardVariant.FOIL)
        assertEquals(1, storage.setStackCount(1, foil, 0, binder))
        assertEquals(3, storage.setStackCount(9, normal, 0, binder))
        assertEquals(4, storage.items(0, binder).size)
        assertEquals(CardVariant.NORMAL, storage.item(0, binder)?.cardVariant)
        assertEquals(binder.binderLayout.totalSlots - 1, storage.freeSpace(binder))
        assertEquals(1, storage.locations(normal).single().pockets.size)
        assertEquals(1, storage.setStackCount(1, normal, 0, binder))
        assertEquals(2, storage.unsortedQuantity(normal))
    }

    @Test
    fun aPocketOnlyStacksOneCardAndEmptiesTogether() {
        val binder = binder()
        val first = own(1, copies = 2)
        storage.setStackCount(2, first, 4, binder)
        assertEquals(0, storage.setStackCount(1, own(2), 4, binder))
        storage.emptyPocket(4, binder)
        assertNull(storage.item(4, binder))
        assertEquals(2, storage.unsortedQuantity(first))
    }

    @Test
    fun stackingInAKeptPocketReleasesIt() {
        val binder = binder()
        storage.toggleHeld(3, binder)
        storage.setStackCount(2, own(1, copies = 2), 3, binder)
        assertTrue(storage.heldSlots(binder).isEmpty())
    }

    @Test
    fun movingSwappingAndClosingGapsKeepStacksTogether() {
        val binder = binder()
        val first = own(1, copies = 2)
        val second = own(2)
        storage.setStackCount(2, first, 3, binder)
        storage.place(second, 7, binder)
        storage.moveItem(storage.item(3, binder)!!, 7)
        assertEquals(listOf(1, 1), storage.items(7, binder).map { it.cardNumber })
        assertEquals(listOf(2), storage.items(3, binder).map { it.cardNumber })
        storage.compact(binder)
        assertEquals(1, storage.items(0, binder).size)
        assertEquals(2, storage.items(1, binder).size)
    }

    @Test
    fun aStackMovesToAnotherBinderInOnePocket() {
        val source = binder()
        val destination = binder("Other")
        storage.setStackCount(3, own(1, copies = 3), 5, source)
        assertEquals(3, storage.moveItems(source.items.toList(), destination).moved)
        assertEquals(3, storage.items(0, destination).size)
        assertEquals(0, source.cardCount)
    }

    @Test
    fun shrinkingABinderRehomesStacksTogether() {
        val binder = binder()
        storage.setStackCount(2, own(1, copies = 2), 30, binder)
        binder.sheetCount = 1
        storage.containerDidChange(binder)
        assertEquals(2, storage.items(0, binder).size)
    }

    /** Backups from iOS can hold stacks; they used to lose every copy but one. */
    @Test
    fun restoringABackupKeepsStacks() {
        val binder = binder()
        storage.setStackCount(3, own(1, copies = 3), 2, binder)
        val saved = InkwellBackup.Container.from(binder).toContainer()
        storage.deleteAll()
        storage.restore(listOf(saved)) { false }
        assertEquals(3, storage.items(2, storage.containers.single()).size)
    }

    @Test
    fun loadingKeepsStacksButSeparatesDifferentCards() = runBlocking {
        val first = own(1, copies = 2)
        val second = own(2, copies = 2)
        val saved = StorageContainer(id = "b", sheetCount = 1)
        saved.items += listOf(first, first, second, second).mapIndexed { i, card -> StoredCard.from(card, 1, 0, "b").also { it.dateStored = i.toLong() } }
        val file = File.createTempFile("storage", ".json").apply { writeText(JsonFileStore.json.encodeToString(StorageManager.serializer, listOf(saved))) }
        val loaded = StorageManager(JsonFileStore(file, StorageManager.serializer, scope), collection)
        loaded.load()
        file.delete()
        assertEquals(listOf(1, 1), loaded.items(0, loaded.containers.single()).map { it.cardNumber })
        assertEquals(listOf(2, 2), loaded.items(1, loaded.containers.single()).map { it.cardNumber })
    }
}
