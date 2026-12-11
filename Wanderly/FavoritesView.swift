import SwiftUI

struct FavoritesView: View {
    struct CountrySection: Identifiable {
        let id: String
        let name: String
        let attractions: [Attraction]
    }

    @Environment(FavoritesStore.self) private var favorites
    @State private var catalog: Result<[Attraction], Error>?

    static func sections(in catalog: [Attraction], savedIDs: Set<String>) -> [CountrySection] {
        let saved = catalog.filter { savedIDs.contains($0.id) }
        return Dictionary(grouping: saved, by: \.countryCode)
            .map { code, attractions in
                CountrySection(id: code, name: Country.displayName(for: code), attractions: attractions)
            }
            .sorted {
                let order = $0.name.compare($1.name, locale: Country.russianLocale)
                return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
            }
    }

    var body: some View {
        Group {
            if favorites.ids.isEmpty {
                emptyList
            } else if let catalog {
                switch catalog {
                case .success(let attractions):
                    let sections = Self.sections(in: attractions, savedIDs: favorites.ids)
                    if sections.isEmpty {
                        emptyList
                    } else {
                        List {
                            ForEach(sections) { section in
                                Section {
                                    ForEach(section.attractions) { attraction in
                                        favoriteRow(attraction)
                                    }
                                } header: {
                                    Text("\(section.name) · \(section.attractions.count)")
                                        .textCase(nil)
                                        .accessibilityLabel("\(section.name), сохранено мест: \(section.attractions.count)")
                                        .accessibilityAddTraits(.isHeader)
                                }
                            }
                        }
                    }
                case .failure:
                    ContentUnavailableView {
                        Label("Не удалось загрузить избранное", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text("Попробуйте загрузить список ещё раз.")
                    } actions: {
                        Button("Повторить", action: loadCatalog)
                    }
                }
            } else {
                ProgressView("Загружаем места…")
            }
        }
        .navigationTitle("Избранное")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if catalog == nil {
                loadCatalog()
            }
        }
    }

    private func favoriteRow(_ attraction: Attraction) -> some View {
        NavigationLink {
            AttractionDetailView(attraction: attraction)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                AttractionThumbnail(attraction: attraction)
                VStack(alignment: .leading, spacing: 4) {
                    Text(attraction.name)
                        .font(.headline)
                    Text(attraction.region)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .swipeActions {
            Button(role: .destructive) {
                favorites.remove(attraction.id)
            } label: {
                Label("Удалить", systemImage: "trash")
            }
        }
    }

    private var emptyList: some View {
        ContentUnavailableView("Нет сохранённых мест", systemImage: "heart",
                               description: Text("Откройте карточку места и добавьте его в избранное."))
    }

    private func loadCatalog() {
        catalog = Result { try AttractionCatalog.load() }
    }
}
