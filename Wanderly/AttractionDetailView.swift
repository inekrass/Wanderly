import MapKit
import SwiftUI

struct AttractionDetailView: View {
    let attraction: Attraction

    @Environment(FavoritesStore.self) private var favorites
    @State private var showsMapError = false

    private var isFavorite: Bool { favorites.ids.contains(attraction.id) }

    private var coordinate: CLLocationCoordinate2D? {
        guard let latitude = attraction.latitude, let longitude = attraction.longitude,
              latitude.isFinite, longitude.isFinite else { return nil }
        let point = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        return CLLocationCoordinate2DIsValid(point) ? point : nil
    }

    var body: some View {
        List {
            Section {
                AttractionGallery(photos: attraction.photos)
            }

            Section {
                Text(attraction.name)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                LabeledContent("Страна", value: Locale(identifier: "ru").localizedString(
                    forRegionCode: attraction.countryCode
                ) ?? attraction.countryCode)
                LabeledContent("Регион", value: attraction.region)
            }

            Section("Описание") {
                Text(attraction.description)
            }

            Section("Категории") {
                ForEach(attraction.categories) { interest in
                    Text(interest.title)
                }
            }

            Section {
                Button {
                    if isFavorite {
                        favorites.remove(attraction.id)
                    } else {
                        favorites.add(attraction.id)
                    }
                } label: {
                    Label(isFavorite ? "Удалить из избранного" : "Добавить в избранное",
                          systemImage: isFavorite ? "heart.fill" : "heart")
                }

                if let coordinate {
                    Button {
                        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
                        let mapItem = MKMapItem(location: location, address: nil)
                        mapItem.name = attraction.name
                        showsMapError = !mapItem.openInMaps()
                    } label: {
                        Label("Открыть на карте", systemImage: "map")
                    }
                }

                if let sourceURL = attraction.sourceURL {
                    Link(destination: sourceURL) {
                        Label("Источник сведений", systemImage: "link")
                    }
                }
            }
        }
        .navigationTitle("Достопримечательность")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Не удалось открыть Карты", isPresented: $showsMapError) {
            Button("ОК", role: .cancel) {}
        }
    }
}
