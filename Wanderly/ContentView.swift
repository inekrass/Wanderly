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
        }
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

private enum Interest: String, CaseIterable, Identifiable {
    case history = "История"
    case architecture = "Архитектура"
    case nature = "Природа"
    case museumsAndArt = "Музеи и искусство"
    case gastronomy = "Гастрономия"
    case unusualPlaces = "Необычные места"

    var id: Self { self }
}

private struct InterestsView: View {
    let country: Country

    @State private var selectedInterests: Set<Interest> = []
    @State private var showsResults = false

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
                        Text(interest.rawValue)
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
        }
    }
}

private struct ResultsView: View {
    let country: Country
    let interests: [Interest]

    var body: some View {
        Form {
            Section("Страна путешествия") {
                Text(country.name)
                    .font(.headline)
            }

            Section {
                ForEach(interests) { interest in
                    Text(interest.rawValue)
                }
            } header: {
                Text("Выбранные категории")
            } footer: {
                Text("Это временный экран результатов. Подбор мест появится позже.")
            }
        }
        .navigationTitle("Результаты")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    ContentView()
}
