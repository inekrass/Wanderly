import SwiftUI

extension Attraction.Photo {
    var localImage: UIImage? {
        guard case let .local(name) = source else { return nil }
        return UIImage(named: name)
    }
}

struct CroppedPhoto: View {
    let image: UIImage

    var body: some View {
        GeometryReader { geometry in
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: geometry.size.width, height: geometry.size.height)
                .clipped()
        }
    }
}

struct AttractionThumbnail: View {
    let attraction: Attraction

    var body: some View {
        if let photo = attraction.photos.first, let image = photo.localImage {
            CroppedPhoto(image: image)
                .frame(width: 76, height: 62)
                .clipShape(.rect(cornerRadius: 10))
                .accessibilityHidden(true)
        }
    }
}

struct AttractionGallery: View {
    let photos: [Attraction.Photo]
    @State private var selectedIndex = 0
    @State private var showsPhotoCredits = false
    private let photoHeight: CGFloat = 224

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Group {
                if let first = photos.first {
                    if photos.count == 1 {
                        page(first)
                    } else {
                        TabView(selection: $selectedIndex) {
                            ForEach(photos.indices, id: \.self) { index in
                                page(photos[index]).tag(index)
                            }
                        }
                        .tabViewStyle(.page(indexDisplayMode: .never))
                        .accessibilityIdentifier("attraction-gallery")
                    }
                } else {
                    placeholder
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: photoHeight)
            .clipShape(.rect(cornerRadius: 14))

            if photos.indices.contains(selectedIndex) {
                if photos.count > 1 {
                    Text("Фото \(selectedIndex + 1) из \(photos.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("gallery-position")
                        .accessibilityAdjustableAction { direction in
                            switch direction {
                            case .increment: selectedIndex = min(selectedIndex + 1, photos.count - 1)
                            case .decrement: selectedIndex = max(selectedIndex - 1, 0)
                            @unknown default: break
                            }
                        }
                }
                attribution(photos[selectedIndex])
            }
        }
        .sheet(isPresented: $showsPhotoCredits) {
            if photos.indices.contains(selectedIndex) {
                PhotoCreditsView(photo: photos[selectedIndex])
            }
        }
    }

    private func page(_ photo: Attraction.Photo) -> some View {
        Group {
            if let image = photo.localImage {
                CroppedPhoto(image: image)
                    .accessibilityLabel(photo.caption ?? "Фотография места")
            } else {
                placeholder
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var placeholder: some View {
        Label("Фотографии пока нет", systemImage: "photo")
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.fill.tertiary)
    }

    private func attribution(_ photo: Attraction.Photo) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let author = photo.author {
                Text("Автор: \(author)")
                    .accessibilityIdentifier("photo-author")
            }
            if let license = photo.license {
                Button("Лицензия \(license)") { showsPhotoCredits = true }
                    .accessibilityIdentifier("photo-credits")
            }
            if let url = photo.originalURL {
                Link("Оригинал на Wikimedia Commons", destination: url)
            }
        }
        .font(.footnote)
        .buttonStyle(.borderless)
    }
}

struct PhotoCreditsView: View {
    @Environment(\.dismiss) private var dismiss
    let photo: Attraction.Photo

    var body: some View {
        NavigationStack {
            List {
                if let title = photo.title { Text(title) }
                if let author = photo.author { Text("Автор: \(author)") }
                if let credit = photo.credit {
                    Section("Дополнительная атрибуция") {
                        Text(credit)
                            .accessibilityIdentifier("photo-attribution-details")
                    }
                }
                if let license = photo.license, let url = photo.licenseURL {
                    Link("Лицензия \(license)", destination: url)
                }
                if let url = photo.originalURL {
                    Link("Оригинал на Wikimedia Commons", destination: url)
                }
                Section("Обработка") {
                    if let modifications = photo.modifications {
                        Text(modifications)
                            .accessibilityIdentifier("photo-modifications")
                    }
                    Text("В приложении отображается кадрированный вид.")
                }
            }
            .navigationTitle("Атрибуция фото")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
