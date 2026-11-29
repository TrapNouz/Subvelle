package app.subspace.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class ReleaseNotesTest {
    private fun note(v: String) = ReleaseNote(v, "2026-11-30", listOf(ReleaseNote.Item("sparkles", "T$v", "D")))
    private val notes = ReleaseNotes(listOf(note("1.3.4"), note("1.3.6"), note("1.3.5"), note("1.4.0")))

    @Test fun showsReleasesSinceLastSeenNewestFirstUpToInstalled() {
        assertEquals(listOf("1.3.6", "1.3.5"), notes.toShow("1.3.4", "1.3.6", hasExistingData = true, enabled = true).map { it.version })
    }
    @Test fun nothingWhenUnchangedOffOrFreshInstall() {
        assertTrue(notes.toShow("1.3.6", "1.3.6", true, true).isEmpty())
        assertTrue(notes.toShow("1.3.4", "1.3.6", true, false).isEmpty())
        assertTrue(notes.toShow(null, "1.3.6", false, true).isEmpty())
        assertTrue(notes.toShow("1.4.0", "1.3.6", true, true).isEmpty())
    }
    @Test fun upgradeFromBeforeTheFeatureShowsOnlyTheInstalledRelease() {
        assertEquals(listOf("1.3.6"), notes.toShow(null, "v1.3.6", true, true).map { it.version })
    }
    @Test fun limitKeepsTheNewest() {
        assertEquals(listOf("1.4.0", "1.3.6"), notes.toShow("1.0.0", "1.4.0", true, true, limit = 2).map { it.version })
    }
    /** The file both apps ship decodes, is newest first, and every entry has content. */
    @Test fun shippedReleaseNotesAreValid() {
        val shipped = ReleaseNotes.decode(File("../../ReleaseNotes/release-notes.json").readText())
        assertTrue(shipped.releases.isNotEmpty())
        assertEquals("Keep the newest release first in the file", shipped.newestFirst.map { it.version }, shipped.releases.map { it.version })
        assertEquals(shipped.releases.size, shipped.releases.map { it.version }.toSet().size)
        shipped.releases.forEach { r ->
            assertEquals(3, r.version.split(".").size)
            assertTrue(r.items.isNotEmpty())
            r.items.forEach { assertTrue(it.title.isNotBlank() && it.detail.isNotBlank()) }
        }
    }
}
