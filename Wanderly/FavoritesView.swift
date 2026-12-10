import SwiftUI

struct FavoritesView: View {
    @Environment(FavoritesStore.self) private var favorites
    @State private var catalog: Result<[Attraction], Error>?

    var body: some View {
        Group {
            if favorites.ids.isEmpty {
                emptyList
            } else if let catalog {
                switch catalog {
                case .success(let attractions):
                    let saved = attractions.filter { favorites.ids.contains($0.id) }
                    if saved.isEmpty {
                        emptyList
                    } else {
                        List(saved) { attraction in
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

    private var emptyList: some View {
        ContentUnavailableView("Нет сохранённых мест", systemImage: "heart",
                               description: Text("Откройте карточку места и добавьте его в избранное."))
    }

    private func loadCatalog() {
        catalog = Result { try AttractionCatalog.load() }
    }
}
