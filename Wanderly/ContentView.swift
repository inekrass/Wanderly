//
//  ContentView.swift
//  Wanderly
//
//  Created by inekrass on 20.11.2026.
//

import SwiftUI

private struct Country: Identifiable {
    let id: String
    let name: String

    var isAvailable: Bool { id == "AM" }

    static let all: [Country] = [
        Country(id: "AM", name: "Армения"),
        Country(id: "GE", name: "Грузия"),
        Country(id: "TR", name: "Турция"),
        Country(id: "IT", name: "Италия"),
        Country(id: "FR", name: "Франция"),
        Country(id: "ES", name: "Испания"),
        Country(id: "JP", name: "Япония"),
        Country(id: "TH", name: "Таиланд")
    ]
}

struct ContentView: View {
    @State private var favorites = FavoritesStore()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "globe.europe.africa")
                            .font(.largeTitle)
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)

                        Text("Куда отправимся?")
                            .font(.largeTitle.bold())
                            .accessibilityAddTraits(.isHeader)

                        Text("Выберите страну для вашего путешествия.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }

                    VStack(spacing: 12) {
                        ForEach(Country.all) { country in
                            NavigationLink {
                                InterestsView(country: country)
                            } label: {
                                CountryRow(country: country)
                            }
                            .buttonStyle(.plain)
                            .disabled(!country.isAvailable)
                            .accessibilityLabel(country.name)
                            .accessibilityValue(country.isAvailable ? "" : "Скоро")
                            .accessibilityHint(country.isAvailable ? "Открывает экран выбора интересов" : "")
                        }
                    }
                }
                .frame(maxWidth: 600, alignment: .leading)
                .padding(20)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Wanderly")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        FavoritesView()
                    } label: {
                        Label("Избранное", systemImage: "heart")
                    }
                    .accessibilityIdentifier("open-favorites")
                }
            }
        }
        .environment(favorites)
    }
}

private struct CountryRow: View {
    let country: Country

    var body: some View {
        HStack(spacing: 16) {
            Text(country.name)
                .font(.headline)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)

            if country.isAvailable {
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
            } else {
                Text("Скоро")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(minHeight: 64)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        .overlay {
            if country.isAvailable {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(Color.accentColor, lineWidth: 2)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}

private struct InterestsView: View {
    let country: Country

    @State private var selectedInterests: Set<Interest> = []
    @State private var showsResults = false
    @State private var resultsSessionID = UUID()

    private var orderedSelection: [Interest] {
        Interest.allCases.filter { selectedInterests.contains($0) }
    }

    var body: some View {
        Form {
            Section {
                Text(country.name)
                    .font(.headline)
            } header: {
                Text("Страна путешествия")
            }

            Section {
                ForEach(Interest.allCases) { interest in
                    Toggle(isOn: Binding(
                        get: { selectedInterests.contains(interest) },
                        set: { isSelected in
                            if isSelected {
                                selectedInterests.insert(interest)
                            } else {
                                selectedInterests.remove(interest)
                            }
                        }
                    )) {
                        Text(interest.title)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(minHeight: 44)
                }
            } header: {
                Text("Что вам интересно?")
            } footer: {
                Text("Выберите одну или несколько категорий. Выбор можно изменить в любой момент.")
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                resultsSessionID = UUID()
                showsResults = true
            } label: {
                Text("Подобрать места")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .disabled(selectedInterests.isEmpty)
            .accessibilityHint(selectedInterests.isEmpty
                ? "Сначала выберите хотя бы одну категорию"
                : "Открывает результаты с выбранными страной и категориями")
            .padding()
            .background(.bar)
        }
        .navigationTitle("Ваши интересы")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showsResults) {
            ResultsView(country: country, interests: orderedSelection)
                .id(resultsSessionID)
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
