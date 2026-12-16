import MapKit
import SwiftUI

struct AttractionDetailView: View {
    let attraction: Attraction

    @Environment(FavoritesStore.self) private var favorites
    @Environment(\.colorScheme) private var colorScheme
    @State private var showsMapError = false

    private var isFavorite: Bool { favorites.ids.contains(attraction.id) }

    private var coordinate: CLLocationCoordinate2D? {
        guard let latitude = attraction.latitude, let longitude = attraction.longitude,
              latitude.isFinite, longitude.isFinite else { return nil }
        let point = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        return CLLocationCoordinate2DIsValid(point) ? point : nil
    }

    var body: some View {
        let colors = WanderlyStyle.Palette(colorScheme)

        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                AttractionGallery(photos: attraction.photos)

                VStack(alignment: .leading, spacing: 8) {
                    Text(attraction.name)
                        .font(.largeTitle.weight(.bold))
                        .accessibilityAddTraits(.isHeader)

                    Text("\(Country.displayName(for: attraction.countryCode)) · \(attraction.region)")
                        .font(.subheadline)
                        .foregroundStyle(colors.text.opacity(0.75))
                }

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        categoryLabels(colors)
                    }
                    .fixedSize(horizontal: true, vertical: false)

                    VStack(alignment: .leading, spacing: 8) {
                        categoryLabels(colors)
                    }
                }

                Text(attraction.description)
                    .font(.body)

                VStack(alignment: .leading, spacing: WanderlyStyle.rowSpacing) {
                    if let coordinate {
                        Button {
                            let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
                            let mapItem = MKMapItem(location: location, address: nil)
                            mapItem.name = attraction.name
                            showsMapError = !mapItem.openInMaps()
                        } label: {
                            Label("Открыть на карте", systemImage: "map")
                                .font(.headline)
                                .multilineTextAlignment(.center)
                                .padding(14)
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .foregroundStyle(WanderlyStyle.background)
                                .background(colors.accent, in: .rect(cornerRadius: WanderlyStyle.cornerRadius))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    if let sourceURL = attraction.sourceURL {
                        Link(destination: sourceURL) {
                            Label("Источник сведений", systemImage: "link")
                                .font(.subheadline.weight(.semibold))
                                .frame(minHeight: 44, alignment: .leading)
                                .foregroundStyle(colors.accent)
                        }
                    }
                }
            }
            .foregroundStyle(colors.text)
            .frame(maxWidth: 600, alignment: .leading)
            .padding(.horizontal, WanderlyStyle.pagePadding)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
        }
        .background(WanderlyStyle.background.ignoresSafeArea())
        .navigationTitle("Достопримечательность")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(WanderlyStyle.background, for: .navigationBar)
        .toolbarBackgroundVisibility(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if isFavorite {
                        favorites.remove(attraction.id)
                    } else {
                        favorites.add(attraction.id)
                    }
                } label: {
                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                        .foregroundStyle(colors.accent)
                }
                .accessibilityLabel(isFavorite ? "Удалить из избранного" : "Добавить в избранное")
                .accessibilityIdentifier("toggle-favorite")
            }
        }
        .alert("Не удалось открыть Карты", isPresented: $showsMapError) {
            Button("ОК", role: .cancel) {}
        }
    }

    private func categoryLabels(_ colors: WanderlyStyle.Palette) -> some View {
        ForEach(attraction.categories) { interest in
            Text(interest.title)
                .font(.footnote.weight(.medium))
                .foregroundStyle(colors.accent)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(colors.accent.opacity(0.11), in: .rect(cornerRadius: WanderlyStyle.cornerRadius))
        }
    }
}
