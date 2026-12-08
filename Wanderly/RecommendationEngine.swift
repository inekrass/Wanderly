// A value-type recommendation session. Inputs are domain models, not a data source or UI.
nonisolated struct RecommendationEngine {
    private let candidates: [Attraction]
    private let interests: Set<Interest>
    private var hasGenerated = false
    private(set) var shownIDs: Set<String> = []

    init(attractions: [Attraction], countryCode: String, interests: Set<Interest>) {
        self.interests = interests
        candidates = attractions.filter {
            $0.countryCode == countryCode && !interests.isDisjoint(with: $0.categories)
        }
    }

    var hasMatches: Bool { !candidates.isEmpty }

    var hasMore: Bool {
        candidates.contains { !shownIDs.contains($0.id) }
    }

    mutating func generate() -> [Attraction] {
        let available = candidates.filter { !shownIDs.contains($0.id) }
        let tiers: [Attraction.Tier]
        if hasGenerated {
            tiers = [.discovery, .mustSee]
        } else {
            // A short first batch stays mustSee-only; discovery is a fallback, not a filler.
            tiers = available.contains { $0.tier == .mustSee } ? [.mustSee] : [.discovery]
        }

        var result: [Attraction] = []
        var covered: Set<Interest> = []
        for tier in tiers {
            var remaining = available.filter { $0.tier == tier && !shownIDs.contains($0.id) }
            while result.count < 4 && !remaining.isEmpty {
                // Re-evaluate coverage after each choice; a single initial sort would be wrong.
                remaining.sort { lhs, rhs in
                    let left = interests.intersection(lhs.categories)
                    let right = interests.intersection(rhs.categories)
                    if left.count != right.count {
                        return left.count > right.count
                    }
                    let leftNew = left.subtracting(covered).count
                    let rightNew = right.subtracting(covered).count
                    if leftNew != rightNew {
                        return leftNew > rightNew
                    }
                    return lhs.id < rhs.id
                }
                let next = remaining.removeFirst()
                result.append(next)
                covered.formUnion(interests.intersection(next.categories))
                shownIDs.insert(next.id)
                remaining.removeAll { $0.id == next.id }
            }
        }
        hasGenerated = true
        return result
    }

    mutating func resetSession() {
        shownIDs.removeAll()
        hasGenerated = false
    }
}
