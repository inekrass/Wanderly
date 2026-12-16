//
//  ContentView.swift
//  Wanderly
//
//  Created by inekrass on 20.11.2026.
//

import SwiftUI

struct Country: Identifiable {
    let id: String

    var name: String { Self.displayName(for: id) }
    var isAvailable: Bool { ["AM", "GE", "TR", "IT", "FR", "ES", "JP", "TH"].contains(id) }

    static let russianLocale = Locale(identifier: "ru")
    static let all = ["AM", "GE", "TR", "IT", "FR", "ES", "JP", "TH"].map(Country.init(id:))

    static func displayName(for code: String) -> String {
        russianLocale.localizedString(forRegionCode: code) ?? code
    }
}

struct ContentView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var favorites = FavoritesStore()
    @State private var covers: [String: Attraction.Photo] = [:]
    @State private var creditCountry: Country?

    // Выбранные обложки привязаны к стабильным ID мест в каталоге.
    private let coverIDs = [
        "AM": "am-garni-temple", "GE": "ge-gergeti", "TR": "tr-goreme",
        "IT": "it-colosseum", "FR": "fr-mont-saint-michel", "ES": "es-alhambra",
        "JP": "jp-itsukushima", "TH": "th-grand-palace"
    ]

    var body: some View {
        let colors = WanderlyStyle.Palette(colorScheme)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("Куда поедем?")
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(colors.text)
                        .accessibilityAddTraits(.isHeader)

                    VStack(spacing: WanderlyStyle.rowSpacing) {
                        ForEach(Country.all) { country in
                            countryRow(country, colors: colors)
                        }
                    }
                }
                .frame(maxWidth: 600, alignment: .leading)
                .padding(.horizontal, WanderlyStyle.pagePadding)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
            }
            .accessibilityIdentifier("country-list")
            .safeAreaInset(edge: .top, spacing: 0) {
                header(colors)
            }
            .background(WanderlyStyle.background.ignoresSafeArea())
            .navigationTitle("Wanderly")
            .toolbarVisibility(.hidden, for: .navigationBar)
            .sheet(item: $creditCountry) { country in
                if let photo = covers[country.id] {
                    PhotoCreditsView(photo: photo)
                }
            }
            .task {
                guard covers.isEmpty, let catalog = try? AttractionCatalog.load() else { return }
                for attraction in catalog where coverIDs[attraction.countryCode] == attraction.id {
                    covers[attraction.countryCode] = attraction.photos.first
                }
            }
        }
        .environment(favorites)
    }

    private func header(_ colors: WanderlyStyle.Palette) -> some View {
        HStack(spacing: 12) {
            Label("Wanderly", systemImage: "location.north.circle")
                .font(.title3.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 8)

            NavigationLink {
                FavoritesView()
            } label: {
                Image(systemName: "heart")
                    .font(.title3)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Избранное")
            .accessibilityIdentifier("open-favorites")
        }
        .foregroundStyle(colors.accent)
        .frame(maxWidth: 600)
        .padding(.horizontal, WanderlyStyle.pagePadding)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(WanderlyStyle.background)
    }

    private func countryRow(_ country: Country, colors: WanderlyStyle.Palette) -> some View {
        let photo = covers[country.id]
        let labelLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))

        return HStack(spacing: 0) {
            NavigationLink {
                InterestsView(country: country)
            } label: {
                labelLayout {
                    Group {
                        if let image = photo?.localImage {
                            CroppedPhoto(image: image)
                        } else {
                            Image(systemName: "photo")
                                .foregroundStyle(colors.secondary)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(WanderlyStyle.background)
                        }
                    }
                    .frame(width: 108, height: 72)
                    .clipShape(.rect(cornerRadius: WanderlyStyle.cornerRadius))
                    .accessibilityHidden(true)

                    HStack(spacing: 8) {
                        Text(country.name)
                            .font(.headline)
                            .foregroundStyle(colors.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Image(systemName: "chevron.right")
                            .font(.subheadline.weight(.semibold))
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            .foregroundStyle(colors.accent)
                            .accessibilityHidden(true)
                    }
                }
                .padding(8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!country.isAvailable)
            .accessibilityLabel(country.name)
            .accessibilityHint("Открывает экран выбора интересов")

            if photo != nil {
                Button {
                    creditCountry = country
                } label: {
                    Image(systemName: "info.circle")
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(colors.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Атрибуция фото: \(country.name)")
                .accessibilityIdentifier("country-photo-credits-\(country.id)")
            }
        }
        .padding(.trailing, 4)
        .background(colors.card, in: .rect(cornerRadius: WanderlyStyle.cornerRadius + 4))
    }
}

private struct InterestsView: View {
    let country: Country

    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedInterests: Set<Interest> = []
    @State private var showsResults = false
    @State private var resultsSessionID = UUID()

    private var orderedSelection: [Interest] {
        Interest.allCases.filter { selectedInterests.contains($0) }
    }

    var body: some View {
        let colors = WanderlyStyle.Palette(colorScheme)
        let canShowResults = !selectedInterests.isEmpty

        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(country.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(colors.accent)

                    Text("Что вам интересно?")
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(colors.text)
                        .accessibilityAddTraits(.isHeader)

                    Text("Выберите одну или несколько категорий")
                        .font(.subheadline)
                        .foregroundStyle(colors.text.opacity(0.78))
                }
                .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: WanderlyStyle.rowSpacing) {
                    ForEach(Interest.allCases) { interest in
                        interestRow(interest, colors: colors)
                    }
                }
            }
            .frame(maxWidth: 600, alignment: .leading)
            .padding(.horizontal, WanderlyStyle.pagePadding)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                resultsSessionID = UUID()
                showsResults = true
            } label: {
                Text("Подобрать места")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(canShowResults ? WanderlyStyle.background : colors.text.opacity(0.65))
                    .background(
                        canShowResults ? colors.accent : colors.accent.opacity(0.10),
                        in: .rect(cornerRadius: WanderlyStyle.cornerRadius)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canShowResults)
            .accessibilityHint(canShowResults
                ? "Открывает результаты с выбранными страной и категориями"
                : "Сначала выберите хотя бы одну категорию")
            .frame(maxWidth: 600)
            .padding(.horizontal, WanderlyStyle.pagePadding)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(WanderlyStyle.background)
        }
        .background(WanderlyStyle.background.ignoresSafeArea())
        .navigationTitle("Ваши интересы")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(WanderlyStyle.background, for: .navigationBar)
        .toolbarBackgroundVisibility(.visible, for: .navigationBar)
        .navigationDestination(isPresented: $showsResults) {
            ResultsView(country: country, interests: orderedSelection)
                .id(resultsSessionID)
        }
    }

    private func interestRow(_ interest: Interest, colors: WanderlyStyle.Palette) -> some View {
        let isSelected = selectedInterests.contains(interest)

        return Button {
            if isSelected {
                selectedInterests.remove(interest)
            } else {
                selectedInterests.insert(interest)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol(for: interest))
                    .frame(width: 30)
                    .foregroundStyle(colors.accent)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .accessibilityHidden(true)

                Text(interest.title)
                    .font(.headline)
                    .foregroundStyle(colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? colors.accent : colors.secondary)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 56)
            .background {
                let shape = RoundedRectangle(cornerRadius: WanderlyStyle.cornerRadius)
                shape.fill(colors.card)
                    .overlay {
                        if isSelected {
                            shape.fill(colors.accent.opacity(0.12))
                        }
                    }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(interest.title)
        .accessibilityValue(isSelected ? "Выбрано" : "Не выбрано")
        .accessibilityIdentifier("interest-\(interest.id)")
    }

    private func symbol(for interest: Interest) -> String {
        switch interest {
        case .history: "clock.arrow.circlepath"
        case .architecture: "building.columns"
        case .nature: "leaf"
        case .museumsAndArt: "paintpalette"
        case .gastronomy: "fork.knife"
        case .unusualPlaces: "sparkles"
        }
    }
}

private struct ResultsView: View {
    let country: Country
    let interests: [Interest]

    @State private var engine: RecommendationEngine?
    @State private var recommendations: [Attraction] = []
    @State private var loadingError: String?

    var body: some View {
        List {
            Section("Ваши предпочтения") {
                Text(country.name)
                    .font(.headline)
                Text(interests.map(\.title).joined(separator: ", "))
                    .foregroundStyle(.secondary)
            }

            if let loadingError {
                ContentUnavailableView {
                    Label("Не удалось загрузить места", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(loadingError)
                } actions: {
                    Button("Повторить") { loadCatalog() }
                }
            } else if let engine {
                if recommendations.isEmpty {
                    ContentUnavailableView {
                        Label(engine.hasMatches ? "Все места показаны" : "Нет подходящих мест",
                              systemImage: engine.hasMatches ? "checkmark.circle" : "magnifyingglass")
                    } description: {
                        Text(engine.hasMatches
                             ? "Вы посмотрели все места для выбранных интересов. Вернитесь назад, чтобы начать новый подбор."
                             : "Для выбранной страны и интересов пока нет мест. Вернитесь назад и измените интересы.")
                    }
                } else {
                    Section("Подобрано для вас") {
                        ForEach(recommendations) { attraction in
                            NavigationLink {
                                AttractionDetailView(attraction: attraction)
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    AttractionThumbnail(attraction: attraction)
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(attraction.name)
                                            .font(.headline)
                                            .accessibilityAddTraits(.isHeader)
                                        Text(attraction.region)
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                        Text(attraction.description)
                                        Text("Совпадает: \(matchingInterests(for: attraction))")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(.vertical, 8)
                                .accessibilityElement(children: .combine)
                            }
                            .accessibilityIdentifier("recommendation-\(attraction.id)")
                        }
                    }
                }
            } else {
                ProgressView("Загружаем места…")
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let engine {
                VStack(spacing: 12) {
                    if !engine.hasMore && !recommendations.isEmpty {
                        Text("Все подходящие места показаны. Для нового подбора вернитесь к интересам.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("catalog-exhausted")
                    }
                    Button {
                        generateMore()
                    } label: {
                        Text("Сгенерировать ещё")
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!engine.hasMore)
                    .accessibilityIdentifier("generate-more")
                    .accessibilityHint("Заменяет подборку новыми местами без повторов")
                }
                .padding()
                .background(.bar)
            }
        }
        .navigationTitle("Рекомендации")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if engine == nil && loadingError == nil {
                loadCatalog()
            }
        }
    }

    private func matchingInterests(for attraction: Attraction) -> String {
        interests.filter { attraction.categories.contains($0) }.map(\.title).joined(separator: ", ")
    }

    private func loadCatalog() {
        do {
            var session = RecommendationEngine(attractions: try AttractionCatalog.load(),
                                               countryCode: country.id, interests: Set(interests))
            recommendations = session.generate()
            engine = session
            loadingError = nil
        } catch {
            engine = nil
            recommendations = []
            loadingError = error.localizedDescription
        }
    }

    private func generateMore() {
        guard var session = engine, session.hasMore else { return }
        recommendations = session.generate()
        engine = session
    }
}

#Preview {
    ContentView()
}
