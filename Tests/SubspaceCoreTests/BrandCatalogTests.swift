import Testing
@testable import SubspaceCore

@Suite("Service presets and brand icons") struct BrandCatalogTests {
    @Test("Every preset has a logo or a brand colour, and names are unique")
    func everyPresetHasABrand() {
        let names = ServicePreset.all.map(\.name)
        #expect(names.count == 332)
        #expect(Set(names).count == names.count)
        let missing = names.filter { BrandCatalog.brand(for: $0) == nil }
        #expect(missing.isEmpty, "No brand for: \(missing)")
        #expect(ServicePreset.all.filter { BrandCatalog.brand(for: $0.name)?.logo != nil }.count >= 240)
    }

    @Test("Names match exactly, by brand, by prefix, and without accents")
    func matching() {
        #expect(BrandCatalog.brand(for: "Netflix")?.logo == "brand-netflix")
        #expect(BrandCatalog.brand(for: "Claude")?.logo == "brand-claude")
        #expect(BrandCatalog.brand(for: "claude pro")?.logo == "brand-claude")
        #expect(BrandCatalog.brand(for: "Spotify Family")?.logo == "brand-spotify")
        #expect(BrandCatalog.brand(for: "YouTube")?.logo == "brand-youtube")
        #expect(BrandCatalog.brand(for: "Disney Plus")?.hex == "113CCF")
        #expect(BrandCatalog.brand(for: "Videotron") == BrandCatalog.brand(for: "Vidéotron"))
        #expect(BrandCatalog.brand(for: "Plan 01") == nil)
        // Whole words only: lookalike names must not borrow another brand's logo.
        #expect(BrandCatalog.brand(for: "Applebee's") == nil)
        #expect(BrandCatalog.brand(for: "Uberti Gym") == nil)
        #expect(BrandCatalog.brand(for: "Notional") == nil)
        #expect(BrandCatalog.brand(for: "Calmer Yoga") == nil)
        #expect(BrandCatalog.brand(for: "YouTube Premium Family")?.logo == "brand-youtube")
        #expect(BrandCatalog.brand(for: "  Netflix   Standard ")?.logo == "brand-netflix")
        #expect(BrandCatalog.brand(for: "Chess.com Diamond")?.logo == "brand-chessdotcom")
        #expect(BrandCatalog.brand(for: "Proton Mail Plus")?.logo == "brand-protonmail")
        #expect(BrandCatalog.brand(for: "AT&T Wireless")?.logo == "brand-atandt")
        #expect(BrandCatalog.brand(for: "Uber Eats")?.logo == "brand-ubereats")
        // Everyday words that start with a brand's letters are not that brand.
        for name in ["Tubing rental", "Ringette club", "Keepers fund", "Mirror gym", "Boxing class", "Entertainment"] { #expect(BrandCatalog.brand(for: name) == nil) }
        #expect(BrandCatalog.brand(for: "My subscription") == nil)
        #expect(BrandCatalog.brand(for: "") == nil)
    }

    @Test("Foreground contrast follows the brand colour")
    func contrast() {
        #expect(Brand(logo: nil, hex: "FFFC00").prefersDarkForeground)   // Snapchat yellow
        #expect(!Brand(logo: nil, hex: "E50914").prefersDarkForeground)  // Netflix red
        #expect(!Brand(logo: nil, hex: "000000").prefersDarkForeground)
    }
}
