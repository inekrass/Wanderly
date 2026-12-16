import SwiftUI

struct FavoritesView: View {
    struct CountrySection: Identifiable {
        let id: String
        let name: String
        let attractions: [Attraction]
    }

    @Environment(FavoritesStore.self) private var favorites
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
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
        let colors = WanderlyStyle.Palette(colorScheme)

        Group {
            if favorites.ids.isEmpty {
                emptyList(colors)
            } else if let catalog {
                switch catalog {
                case .success(let attractions):
                    let sections = Self.sections(in: attractions, savedIDs: favorites.ids)
                    if sections.isEmpty {
                        emptyList(colors)
                    } else {
                        List {
                            ForEach(sections) { section in
                                Section {
                                    ForEach(section.attractions) { attraction in
                                        favoriteRow(attraction, colors: colors)
                                    }
                                } header: {
                                    Text("\(section.name) · \(section.attractions.count)")
                                        .font(.headline)
                                        .foregroundStyle(colors.text)
                                        .textCase(nil)
                                        .accessibilityLabel("\(section.name), сохранено мест: \(section.attractions.count)")
                                        .accessibilityIdentifier("favorites-country-\(section.id)")
                                        .accessibilityAddTraits(.isHeader)
                                }
                                .listSectionSeparator(.hidden)
                            }
                        }
                        .listStyle(.plain)
                        .scrollContentBackground(.hidden)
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
        .background(WanderlyStyle.background.ignoresSafeArea())
        .navigationTitle("Избранное")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(WanderlyStyle.background, for: .navigationBar)
        .toolbarBackgroundVisibility(.visible, for: .navigationBar)
        .task {
            if catalog == nil {
                loadCatalog()
            }
        }
    }

    private func favoriteRow(_ attraction: Attraction, colors: WanderlyStyle.Palette) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        let shape = RoundedRectangle(cornerRadius: WanderlyStyle.cornerRadius + 4)

        return NavigationLink {
            AttractionDetailView(attraction: attraction)
        } label: {
            layout {
                AttractionThumbnail(attraction: attraction, colors: colors)

                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(attraction.name)
                            .font(.headline)
                            .foregroundStyle(colors.text)
                        Text(attraction.region)
                            .font(.subheadline)
                            .foregroundStyle(colors.text.opacity(0.75))
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(colors.accent)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .accessibilityHidden(true)
                }
            }
            .padding(8)
            .padding(.trailing, 4)
            .background(colors.card, in: shape)
            .contentShape(shape)
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
        .navigationLinkIndicatorVisibility(.hidden)
        .accessibilityIdentifier("favorite-\(attraction.id)")
        .listRowInsets(EdgeInsets(top: WanderlyStyle.rowSpacing / 2, leading: WanderlyStyle.pagePadding,
                                 bottom: WanderlyStyle.rowSpacing / 2, trailing: WanderlyStyle.pagePadding))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .swipeActions {
            Button(role: .destructive) {
                favorites.remove(attraction.id)
            } label: {
                Label("Удалить", systemImage: "trash")
            }
        }
    }

    private func emptyList(_ colors: WanderlyStyle.Palette) -> some View {
        ScrollView {
            VStack(spacing: WanderlyStyle.rowSpacing) {
                Image(systemName: "heart")
                    .font(.largeTitle)
                    .foregroundStyle(colors.accent)
                    .accessibilityHidden(true)

                Text("Избранное пока пусто")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(colors.text)
                    .accessibilityAddTraits(.isHeader)

                Text("Сохраняйте понравившиеся места, чтобы вернуться к ним позже")
                    .foregroundStyle(colors.text.opacity(0.75))
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: 480)
            .padding(WanderlyStyle.pagePadding)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        }
        .defaultScrollAnchor(.center, for: .alignment)
    }

    private func loadCatalog() {
        catalog = Result { try AttractionCatalog.load() }
    }
}
