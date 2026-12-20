package co.brevinb.inkwellkeeper.model

enum class CardFilter(val displayName: String) {
    ALL("All"),
    CHARACTER("Characters"),
    ACTION("Actions"),
    SONG("Songs"),
    ITEM("Items"),
    LOCATION("Locations");

    /** Songs are stored as "Action - Song", so they count as both Actions and Songs (mirrors iOS). */
    fun matches(type: String): Boolean = when (this) {
        ALL -> true
        CHARACTER -> type == "Character"
        ACTION -> type.startsWith("Action")
        SONG -> type.contains("Song", ignoreCase = true)
        ITEM -> type == "Item"
        LOCATION -> type == "Location"
    }
}
