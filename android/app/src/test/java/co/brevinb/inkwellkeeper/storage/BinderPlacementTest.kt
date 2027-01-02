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
import kotlinx.serialization.builtins.ListSerializer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class BinderPlacementTest {
    // A cancelled scope: nothing is written to disk and no prices are fetched.
    private val scope = CoroutineScope(Job().apply { cancel() })
    private val collection = CollectionManager(JsonFileStore(File("unused"), ListSerializer(CollectedCard.serializer()), scope), scope)
    private val storage = StorageManager(JsonFileStore(File("unused"), StorageManager.serializer, scope), collection)

    private fun card(number: Int, variant: CardVariant = CardVariant.NORMAL) = LorcanaCard(
        id = "T-$number-$variant", name = "Card $number", cost = 1, type = "Character", rarity = CardRarity.COMMON,
        setName = "Test", imageUrl = "", variant = variant, cardNumber = number, uniqueId = "T-$number",
    )

    private fun own(vararg cards: LorcanaCard, copies: Int = 1) {
        cards.forEach { collection.addCard(it, copies, bulkImport = true) }
        collection.finalizeBulkImport()
    }

    /** One double-sided sheet: 18 pockets. */
    private fun binder() = storage.createContainer("Binder", StorageKind.BINDER) { it.sheetCount = 1 }

    private fun StorageContainer.slots() = items.associate { it.slotIndex to it.cardNumber }

    @Test
    fun bulkAddStartsAtTheChosenPocketAndSkipsKeptOnes() {
        val binder = binder()
        own(card(1), card(2), card(3))
        storage.toggleHeld(10, binder)
        storage.storeAddingToCollection(listOf(card(1) to 1, card(2) to 1, card(3) to 1), binder, startingAt = 9)
        assertEquals(mapOf(9 to 1, 11 to 2, 12 to 3), binder.slots())
    }

    @Test
    fun bulkAddOnlyCollectsCardsThatFitAfterTheStart() {
        val binder = binder()
        val result = storage.storeAddingToCollection((1..5).map { card(it) to 1 }, binder, startingAt = 16)
        assertEquals(StorageManager.StoreResult(stored = 2, added = 2), result)
        assertEquals(0, collection.ownedQuantity(card(3)))
    }

    @Test
    fun keptPocketsAreNotFreeSpaceButTakeACardByHand() {
        val binder = binder()
        (0 until 18).forEach { storage.toggleHeld(it, binder) }
        own(card(1))
        assertTrue(storage.isFull(binder))
        assertEquals(0, storage.store(card(1), 1, binder))
        assertTrue(storage.place(card(1), 4, binder))
        assertFalse(4 in storage.heldSlots(binder))
    }

    @Test
    fun aPocketKeptForACardTakesThatCardEvenWhenTheBinderIsOtherwiseFull() {
        val binder = binder()
        binder.placeholders = (0 until 18).map { PocketPlaceholder(it, "Test", it + 1) }
        assertEquals(1, storage.storeAddingToCollection(listOf(card(7, CardVariant.FOIL) to 2, card(40) to 1), binder).stored)
        assertEquals(mapOf(6 to 7), binder.slots())
        assertEquals(17, binder.placeholders.size)
    }

    @Test
    fun closingGapsKeepsKeptPockets() {
        assertEquals(mapOf(3 to 0, 5 to 2), BinderLayout.compactionMap(listOf(5, 3), held = setOf(1)))
    }

    @Test
    fun oneOfEachPrefersTheFoilAndSkipsCardsAlreadyInTheBinder() {
        val binder = binder()
        own(card(1), card(2), copies = 3)
        own(card(2, CardVariant.FOIL), card(3, CardVariant.FOIL))
        storage.store(card(1), 1, binder)
        val plan = storage.autoFillPlan(binder, collection.collectedCards, BinderSortOrder.SET_NUMBER, AutoFillOptions(oneOfEach = true, preferFoil = true))
        storage.autoFill(binder, plan, BinderSortOrder.SET_NUMBER)
        assertEquals(listOf(1 to "Normal", 2 to "Foil", 3 to "Foil"), binder.items.sortedBy { it.slotIndex }.map { it.cardNumber to it.variant })
    }

    @Test
    fun plainAutoFillStillPlacesEveryCopy() {
        val binder = binder()
        own(card(1), card(2), copies = 2)
        val plan = storage.autoFillPlan(binder, collection.collectedCards, BinderSortOrder.SET_NUMBER)
        storage.autoFill(binder, plan, BinderSortOrder.SET_NUMBER)
        assertEquals(mapOf(0 to 1, 1 to 1, 2 to 2, 3 to 2), binder.slots())
    }

    @Test
    fun missingNumbersBecomeKeptPocketsThatTheirCardLaterFills() {
        val binder = binder()
        // Numbers 1–6 are the main set; 7–9 are Enchanteds nobody has yet.
        val printings = (1..9).associateWith { if (it <= 6) CardVariant.NORMAL else CardVariant.ENCHANTED }
        own(card(2), card(5))
        val plan = AutoFillPlan.forOpenBinder(
            listOf(card(2), card(5)), storage.unsortedQuantitiesByIdentity(), binder.items, binder.placeholders,
            AutoFillOptions(oneOfEach = true, gapsForMissing = true), "Test", printings,
        )
        assertEquals(4, plan.gapCount)
        storage.autoFill(binder, plan, BinderSortOrder.SET_NUMBER, startingAt = 9)
        assertEquals(mapOf(10 to 2, 13 to 5), binder.slots())
        assertEquals(setOf(9, 11, 12, 14), storage.heldSlots(binder))

        own(card(4), card(30))
        storage.store(card(30), 1, binder)
        storage.store(card(4), 1, binder)
        assertEquals(mapOf(10 to 2, 13 to 5, 0 to 30, 12 to 4), binder.slots())
    }

    @Test
    fun numbersTheCatalogLacksStillGetAPocket() {
        val printings = listOf(1, 2, 4).associateWith { CardVariant.NORMAL }
        val plan = AutoFillPlan.forOpenBinder(
            listOf(card(1), card(4)), mapOf(card(1).identityKey to 1, card(4).identityKey to 1), emptyList(), emptyList(),
            AutoFillOptions(gapsForMissing = true), "Test", printings,
        )
        assertEquals(listOf(2, 3), plan.steps.filterIsInstance<AutoFillPlan.Gap>().map { it.number })
        assertEquals(AutoFillPlan.Place(card(4)), plan.steps[3])
    }

    @Test
    fun checklistPicksOnePrintingPerPocket() {
        val cards = listOf(card(1), card(1, CardVariant.FOIL), card(2), card(3))
        fun chosen(preferFoil: Boolean) = AutoFillPlan.forChecklist(cards, setOf(2), preferFoil) { it.cardNumber!! - 1 }
            .steps.map { (it as AutoFillPlan.Place).card.let { c -> c.cardNumber to c.variant } }
        assertEquals(listOf(1 to CardVariant.NORMAL, 2 to CardVariant.NORMAL), chosen(false))
        assertEquals(listOf(1 to CardVariant.FOIL, 2 to CardVariant.NORMAL), chosen(true))
    }

    @Test
    fun backupsCarryKeptPocketsAndOldBackupsStillLoad() {
        val binder = binder()
        storage.toggleHeld(3, binder)
        val saved = InkwellBackup.Container.from(binder)
        assertEquals(listOf(PocketPlaceholder(3)), saved.toContainer().placeholders)
        assertEquals(emptyList<PocketPlaceholder>(), saved.copy(placeholders = null).toContainer().placeholders)
        storage.deleteAll()
        storage.restore(listOf(saved.toContainer())) { false }
        assertEquals(setOf(3), storage.heldSlots(storage.containers.single()))
    }
}
