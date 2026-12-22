import Foundation
public struct ServicePreset: Identifiable, Sendable {
    public var id: String { name }
    public let name: String
    public let category: Category
    public var symbol: String { category.symbol }
    public var initials: String { String(name.split(separator: " ").prefix(2).compactMap(\.first)) }
    public static let all: [Self] = {
        let groups: [(Category, [String])] = [
            (.streaming, ["Netflix", "Disney+", "YouTube Premium", "Apple TV", "Prime Video", "Hulu", "HBO Max", "Peacock", "Paramount+", "Crunchyroll", "MUBI", "BritBox", "Shudder", "Discovery+", "Criterion Channel", "Fubo", "DAZN", "YouTube TV", "Crave", "CBC Gem", "ICI TOU.TV EXTRA", "Club illico", "Nebula", "Plex Pass", "ESPN+", "Sling TV", "NBA League Pass", "Apple One", "Tubi", "Starz", "AMC+", "ITVX", "Channel 4", "Viaplay", "Floatplane", "NHL", "MLB.TV", "F1 TV", "UFC Fight Pass", "TSN+", "Sportsnet+", "Letterboxd Pro", "Trakt VIP", "Vimeo", "Emby Premiere", "Infuse Pro"]),
            (.music, ["Spotify", "Apple Music", "Tidal", "YouTube Music", "Deezer", "Amazon Music", "SoundCloud Go", "Qobuz", "Pandora", "SiriusXM", "iHeartRadio", "Napster", "Mixcloud", "Audiomack", "Last.fm Pro", "Beatport", "Pocket Casts Plus", "Overcast Premium", "DistroKid"]),
            (.ai, ["ChatGPT", "Claude", "Gemini", "Perplexity", "Cursor", "Midjourney", "GitHub Copilot", "Runway", "ElevenLabs", "Poe", "Le Chat Pro", "DeepL Pro", "SuperGrok", "Character.AI", "Suno", "DeepSeek", "Kimi", "Windsurf", "Replit", "v0", "Hugging Face Pro", "OpenRouter", "Ollama", "Warp"]),
            (.gaming, ["Xbox Game Pass", "PlayStation Plus", "Nintendo Switch Online", "Roblox Premium", "EA Play", "Ubisoft+", "GeForce NOW", "Apple Arcade", "Humble Choice", "Final Fantasy XIV", "World of Warcraft", "Twitch Turbo", "Discord Nitro", "Google Play Pass", "Chess.com", "Fortnite Crew"]),
            (.privacy, ["Mullvad", "Proton", "NordVPN", "Surfshark", "1Password", "Bitwarden", "addy.io", "ExpressVPN", "IVPN", "SimpleLogin", "Dashlane", "Proton VPN", "Kagi", "Proton Mail", "LastPass", "Keeper", "Private Internet Access", "Norton 360", "McAfee", "Bitdefender", "Malwarebytes", "Kaspersky", "Avast", "AdGuard", "NextDNS", "Tuta", "Fastmail"]),
            (.productivity, ["Microsoft 365", "Notion", "Adobe Creative Cloud", "Todoist", "Evernote", "Slack", "Zoom", "Canva", "Fantastical", "Things Cloud", "Grammarly", "Obsidian Sync", "Readwise", "Superhuman", "Medium", "Feedly Pro", "Google Workspace", "Trello", "Asana", "ClickUp", "Airtable", "Miro", "Loom", "Calendly", "Zapier", "IFTTT", "TickTick", "Coda", "Zoho", "Typeform", "Toggl Track", "Clockify", "Mailchimp", "Buffer", "Hootsuite", "QuickBooks", "Xero", "Overleaf", "Instapaper", "Inoreader", "Picsart", "VSCO", "Freepik", "Envato", "CapCut Pro"]),
            (.cloud, ["iCloud+", "Google One", "Dropbox", "Box", "OneDrive", "Backblaze", "pCloud", "MEGA", "Sync.com", "Proton Drive", "Ente Photos", "Nextcloud", "Synology C2", "Filen"]),
            (.fitness, ["Apple Fitness+", "Strava", "Peloton", "Fitbod", "Headspace", "Calm", "MyFitnessPal", "Whoop", "Oura", "Nike Training", "ClassPass", "AllTrails+", "Fitbit Premium", "Garmin Connect+", "Zwift", "Hevy Pro", "Komoot", "Runkeeper Go", "Noom"]),
            (.education, ["Duolingo", "Coursera", "Skillshare", "MasterClass", "Brilliant", "LinkedIn Learning", "Codecademy", "Babbel", "DataCamp", "Blinkist", "Udemy Personal Plan", "Kobo Plus", "edX", "Pluralsight", "Quizlet Plus", "O'Reilly", "Udacity", "Scribd", "Wattpad Premium", "Webtoon", "Rosetta Stone"]),
            (.news, ["The New York Times", "The Washington Post", "The Economist", "The Guardian", "Financial Times", "The Wall Street Journal", "The Atlantic", "The New Yorker", "Apple News+", "The Globe and Mail", "Bloomberg", "Toronto Star", "Le Devoir"]),
            (.hosting, ["Squarespace", "Wix", "Webflow", "WordPress.com", "Ghost", "Shopify", "DigitalOcean", "Linode", "Hetzner", "Cloudflare", "Vercel", "Netlify", "Google Cloud", "GoDaddy", "Namecheap", "Porkbun", "Hostinger", "IONOS", "WP Engine", "Vultr", "Fly.io", "Supabase", "Framer"]),
            (.developer, ["GitHub", "GitLab", "JetBrains", "Tower", "Postman", "Sentry", "Linear", "Figma", "Sketch", "Docker", "Expo", "Raycast", "Setapp", "Tailscale", "Datadog", "MongoDB Atlas", "Grafana Cloud"]),
            (.other, ["Audible", "Kindle Unlimited", "Patreon", "Substack", "Amazon Prime", "Costco", "Instacart+", "Uber One", "DoorDash DashPass", "NYT Games", "X Premium", "Snapchat+", "Telegram Premium", "Reddit Premium", "Tinder", "Bumble", "Hinge", "Lyft Pink", "Skip+", "Fizz", "Vidéotron", "Bell", "Rogers", "Telus", "Koodo", "Fido", "Walmart+", "HelloFresh", "Uber Eats", "Deliveroo Plus", "Starlink", "Tesla Connectivity", "Ring Home", "Arlo Secure", "Wyze Cam Plus", "Verizon", "AT&T", "T-Mobile", "Vodafone", "Freedom Mobile", "Public Mobile", "Virgin Plus", "Revolut", "N26", "Monzo", "TradingView", "YNAB", "Ko-fi"])
        ]
        return groups.flatMap { category, names in names.map { Self(name: $0, category: category) } }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }()
}
