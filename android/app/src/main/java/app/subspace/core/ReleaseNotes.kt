package app.subspace.core

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/** The update log ("What's new"), from ReleaseNotes/release-notes.json, the same file the iPhone app uses. */
@Serializable
data class ReleaseNote(val version: String, val date: String, val items: List<Item>) {
    /** `symbol` is an SF Symbol name for iPhone; Android shows its own bullet. */
    @Serializable
    data class Item(val symbol: String, val title: String, val detail: String)
}

@Serializable
data class ReleaseNotes(val releases: List<ReleaseNote>) {
    /** All releases, newest first. */
    val newestFirst: List<ReleaseNote>
        get() = releases.sortedWith { a, b -> if (AppVersion.isNewer(a.version, b.version)) -1 else if (AppVersion.isNewer(b.version, a.version)) 1 else 0 }

    /**
     * What to show when the app opens (same rules as iPhone): releases after [lastSeen], up to and
     * including [installed], newest first, at most [limit]. Nothing on a first install, when turned
     * off, or when nothing changed. Used before this feature existed (no [lastSeen] but data): only
     * the installed release.
     */
    fun toShow(lastSeen: String?, installed: String, hasExistingData: Boolean, enabled: Boolean, limit: Int = 5): List<ReleaseNote> {
        if (!enabled) return emptyList()
        val candidates = newestFirst.filter { !AppVersion.isNewer(it.version, installed) }
        if (lastSeen == null) {
            if (!hasExistingData) return emptyList()
            return candidates.filter { AppVersion.normalized(it.version) == AppVersion.normalized(installed) }
        }
        return candidates.filter { AppVersion.isNewer(it.version, lastSeen) }.take(limit)
    }

    companion object {
        private val json = Json { ignoreUnknownKeys = true }
        fun decode(text: String): ReleaseNotes = json.decodeFromString(serializer(), text)
    }
}
