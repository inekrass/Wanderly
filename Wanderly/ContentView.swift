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
                                InterestsView()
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

private struct InterestsView: View {
    var body: some View {
        Text("Ваши интересы")
            .font(.largeTitle.bold())
            .multilineTextAlignment(.center)
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Ваши интересы")
            .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    ContentView()
}
