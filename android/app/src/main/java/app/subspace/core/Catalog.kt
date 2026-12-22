package app.subspace.core

import androidx.compose.runtime.Immutable
import java.math.BigDecimal
import java.time.LocalDate
import java.time.ZoneId

@Immutable
data class ServicePreset(val name: String, val category: Category) {
    val initials: String get() = name.split(" ").filter { it.isNotEmpty() }.take(2).map { it.first() }.joinToString("")

    companion object {
        /** Same 332 services as the iOS app. Names only: no logos and no assumed prices. */
        val all: List<ServicePreset> by lazy {
            val groups = listOf(
                Category.STREAMING to listOf("Netflix", "Disney+", "YouTube Premium", "Apple TV", "Prime Video", "Hulu", "HBO Max", "Peacock", "Paramount+", "Crunchyroll", "MUBI", "BritBox", "Shudder", "Discovery+", "Criterion Channel", "Fubo", "DAZN", "YouTube TV", "Crave", "CBC Gem", "ICI TOU.TV EXTRA", "Club illico", "Nebula", "Plex Pass", "ESPN+", "Sling TV", "NBA League Pass", "Apple One", "Tubi", "Starz", "AMC+", "ITVX", "Channel 4", "Viaplay", "Floatplane", "NHL", "MLB.TV", "F1 TV", "UFC Fight Pass", "TSN+", "Sportsnet+", "Letterboxd Pro", "Trakt VIP", "Vimeo", "Emby Premiere", "Infuse Pro"),
                Category.MUSIC to listOf("Spotify", "Apple Music", "Tidal", "YouTube Music", "Deezer", "Amazon Music", "SoundCloud Go", "Qobuz", "Pandora", "SiriusXM", "iHeartRadio", "Napster", "Mixcloud", "Audiomack", "Last.fm Pro", "Beatport", "Pocket Casts Plus", "Overcast Premium", "DistroKid"),
                Category.AI to listOf("ChatGPT", "Claude", "Gemini", "Perplexity", "Cursor", "Midjourney", "GitHub Copilot", "Runway", "ElevenLabs", "Poe", "Le Chat Pro", "DeepL Pro", "SuperGrok", "Character.AI", "Suno", "DeepSeek", "Kimi", "Windsurf", "Replit", "v0", "Hugging Face Pro", "OpenRouter", "Ollama", "Warp"),
                Category.GAMING to listOf("Xbox Game Pass", "PlayStation Plus", "Nintendo Switch Online", "Roblox Premium", "EA Play", "Ubisoft+", "GeForce NOW", "Apple Arcade", "Humble Choice", "Final Fantasy XIV", "World of Warcraft", "Twitch Turbo", "Discord Nitro", "Google Play Pass", "Chess.com", "Fortnite Crew"),
                Category.PRIVACY to listOf("Mullvad", "Proton", "NordVPN", "Surfshark", "1Password", "Bitwarden", "addy.io", "ExpressVPN", "IVPN", "SimpleLogin", "Dashlane", "Proton VPN", "Kagi", "Proton Mail", "LastPass", "Keeper", "Private Internet Access", "Norton 360", "McAfee", "Bitdefender", "Malwarebytes", "Kaspersky", "Avast", "AdGuard", "NextDNS", "Tuta", "Fastmail"),
                Category.PRODUCTIVITY to listOf("Microsoft 365", "Notion", "Adobe Creative Cloud", "Todoist", "Evernote", "Slack", "Zoom", "Canva", "Fantastical", "Things Cloud", "Grammarly", "Obsidian Sync", "Readwise", "Superhuman", "Medium", "Feedly Pro", "Google Workspace", "Trello", "Asana", "ClickUp", "Airtable", "Miro", "Loom", "Calendly", "Zapier", "IFTTT", "TickTick", "Coda", "Zoho", "Typeform", "Toggl Track", "Clockify", "Mailchimp", "Buffer", "Hootsuite", "QuickBooks", "Xero", "Overleaf", "Instapaper", "Inoreader", "Picsart", "VSCO", "Freepik", "Envato", "CapCut Pro"),
                Category.CLOUD to listOf("iCloud+", "Google One", "Dropbox", "Box", "OneDrive", "Backblaze", "pCloud", "MEGA", "Sync.com", "Proton Drive", "Ente Photos", "Nextcloud", "Synology C2", "Filen"),
                Category.FITNESS to listOf("Apple Fitness+", "Strava", "Peloton", "Fitbod", "Headspace", "Calm", "MyFitnessPal", "Whoop", "Oura", "Nike Training", "ClassPass", "AllTrails+", "Fitbit Premium", "Garmin Connect+", "Zwift", "Hevy Pro", "Komoot", "Runkeeper Go", "Noom"),
                Category.EDUCATION to listOf("Duolingo", "Coursera", "Skillshare", "MasterClass", "Brilliant", "LinkedIn Learning", "Codecademy", "Babbel", "DataCamp", "Blinkist", "Udemy Personal Plan", "Kobo Plus", "edX", "Pluralsight", "Quizlet Plus", "O'Reilly", "Udacity", "Scribd", "Wattpad Premium", "Webtoon", "Rosetta Stone"),
                Category.NEWS to listOf("The New York Times", "The Washington Post", "The Economist", "The Guardian", "Financial Times", "The Wall Street Journal", "The Atlantic", "The New Yorker", "Apple News+", "The Globe and Mail", "Bloomberg", "Toronto Star", "Le Devoir"),
                Category.HOSTING to listOf("Squarespace", "Wix", "Webflow", "WordPress.com", "Ghost", "Shopify", "DigitalOcean", "Linode", "Hetzner", "Cloudflare", "Vercel", "Netlify", "Google Cloud", "GoDaddy", "Namecheap", "Porkbun", "Hostinger", "IONOS", "WP Engine", "Vultr", "Fly.io", "Supabase", "Framer"),
                Category.DEVELOPER to listOf("GitHub", "GitLab", "JetBrains", "Tower", "Postman", "Sentry", "Linear", "Figma", "Sketch", "Docker", "Expo", "Raycast", "Setapp", "Tailscale", "Datadog", "MongoDB Atlas", "Grafana Cloud"),
                Category.OTHER to listOf("Audible", "Kindle Unlimited", "Patreon", "Substack", "Amazon Prime", "Costco", "Instacart+", "Uber One", "DoorDash DashPass", "NYT Games", "X Premium", "Snapchat+", "Telegram Premium", "Reddit Premium", "Tinder", "Bumble", "Hinge", "Lyft Pink", "Skip+", "Fizz", "Vidéotron", "Bell", "Rogers", "Telus", "Koodo", "Fido", "Walmart+", "HelloFresh", "Uber Eats", "Deliveroo Plus", "Starlink", "Tesla Connectivity", "Ring Home", "Arlo Secure", "Wyze Cam Plus", "Verizon", "AT&T", "T-Mobile", "Vodafone", "Freedom Mobile", "Public Mobile", "Virgin Plus", "Revolut", "N26", "Monzo", "TradingView", "YNAB", "Ko-fi")
            )
            groups.flatMap { (category, names) -> names.map { ServicePreset(it, category) } }.sortedWith(compareBy(String.CASE_INSENSITIVE_ORDER) { it.name })
        }
    }
}

enum class SubscriptionScope(val label: String) { ALL("All"), ACTIVE("Active"), PAUSED("Paused"), CANCELED("Canceled"), ARCHIVED("Archived") }
enum class SubscriptionSort(val label: String) { RENEWAL("Next renewal"), AMOUNT("Payment amount"), NAME("Name") }

@Immutable
data class SubscriptionListQuery(
    val search: String = "",
    val category: Category? = null,
    val scope: SubscriptionScope = SubscriptionScope.ALL,
    val sort: SubscriptionSort = SubscriptionSort.RENEWAL,
) {
    fun apply(records: List<SubscriptionRecord>, reportingCurrency: String, rates: ExchangeRates, today: LocalDate = LocalDate.now(), zone: ZoneId = ZoneId.systemDefault()): List<SubscriptionRecord> {
        val filtered = records.filter { record ->
            (if (scope == SubscriptionScope.ARCHIVED) record.archived else !record.archived) &&
                (scope == SubscriptionScope.ALL || scope == SubscriptionScope.ARCHIVED || record.status.label == scope.label) &&
                (category == null || record.category == category) &&
                (search.isEmpty() || record.name.contains(search, ignoreCase = true) || record.notes.contains(search, ignoreCase = true))
        }
        // Resolve recurrence/FX once per record, rather than inside the sorting comparator.
        val engine = RecurrenceEngine(zone)
        val dates = filtered.associate { it.id to (engine.nextPayment(it, today)?.date ?: LocalDate.MAX) }
        val amounts = filtered.associate { it.id to (rates.convert(it.amount, it.currency, reportingCurrency) ?: BigDecimal.ONE.negate()) }
        val byName = compareBy<SubscriptionRecord, String>(String.CASE_INSENSITIVE_ORDER) { it.name }.thenBy { it.id }
        return filtered.sortedWith(when (sort) {
            SubscriptionSort.RENEWAL -> compareBy<SubscriptionRecord> { dates.getValue(it.id) }.then(byName)
            SubscriptionSort.AMOUNT -> compareByDescending<SubscriptionRecord> { amounts.getValue(it.id) }.then(byName)
            SubscriptionSort.NAME -> byName
        })
    }
}

/** File naming, retention and freshness rules for automatic folder backups (same as iOS). */
object BackupPlan {
    const val LATEST_FILE_NAME = "Subvelle Backup.json"
    const val SNAPSHOTS_KEPT = 14
    const val OVERDUE_AFTER_DAYS = 7
    private val snapshotPattern = Regex("^Subvelle Backup \\d{4}-\\d{2}-\\d{2}\\.json$")

    fun snapshotName(day: LocalDate): String = "Subvelle Backup $day.json"
    fun isSnapshot(name: String): Boolean = snapshotPattern.matches(name)
    /** Dated copies beyond the newest [keep], oldest first. Other files in the folder are never returned. */
    fun snapshotsToPrune(names: List<String>, keep: Int = SNAPSHOTS_KEPT): List<String> =
        names.filter(::isSnapshot).sortedDescending().drop(maxOf(keep, 0)).sorted()
    fun isDue(lastBackupMillis: Long?, nowMillis: Long = System.currentTimeMillis()): Boolean =
        lastBackupMillis == null || nowMillis - lastBackupMillis >= 86_400_000
    /**
     * At launch or on return to the app: back up now when a change never reached the backup, the
     * last attempt failed, or a day has passed.
     */
    fun shouldCatchUp(lastBackupMillis: Long?, pending: Boolean, failed: Boolean, nowMillis: Long = System.currentTimeMillis()): Boolean =
        pending || failed || isDue(lastBackupMillis, nowMillis)
    /** An empty or unreadable list must never replace the last good backup (for example after storage loss). */
    fun mayReplaceBackup(recordCount: Int, loadFailed: Boolean): Boolean = recordCount > 0 && !loadFailed
    fun isOverdue(lastBackupMillis: Long?, today: LocalDate = LocalDate.now(), zone: ZoneId = ZoneId.systemDefault()): Boolean {
        if (lastBackupMillis == null) return true
        val day = java.time.Instant.ofEpochMilli(lastBackupMillis).atZone(zone).toLocalDate()
        return java.time.temporal.ChronoUnit.DAYS.between(day, today) >= OVERDUE_AFTER_DAYS
    }
}
