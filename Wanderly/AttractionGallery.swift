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
    let colors: WanderlyStyle.Palette

    var body: some View {
        Group {
            if let image = attraction.photos.first?.localImage {
                CroppedPhoto(image: image)
                    .accessibilityHidden(true)
            } else {
                Image(systemName: "photo")
                    .foregroundStyle(colors.accent)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(colors.accent.opacity(0.10))
                    .accessibilityLabel("Фотографии пока нет")
            }
        }
        .frame(width: 96, height: 64)
        .clipShape(.rect(cornerRadius: WanderlyStyle.cornerRadius))
    }
}

struct AttractionGallery: View {
    let photos: [Attraction.Photo]

    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedIndex = 0
    @State private var showsPhotoCredits = false

    var body: some View {
        let colors = WanderlyStyle.Palette(colorScheme)

        VStack(alignment: .leading, spacing: 10) {
            Color.clear
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .overlay {
                    if photos.count > 1 {
                        TabView(selection: $selectedIndex) {
                            ForEach(photos.indices, id: \.self) { index in
                                page(photos[index], colors: colors).tag(index)
                            }
                        }
                        .tabViewStyle(.page(indexDisplayMode: .never))
                        .accessibilityIdentifier("attraction-gallery")
                    } else if let photo = photos.first {
                        page(photo, colors: colors)
                    } else {
                        placeholder(colors)
                    }
                }
                .clipShape(.rect(cornerRadius: WanderlyStyle.cornerRadius))

            if photos.indices.contains(selectedIndex) {
                let photo = photos[selectedIndex]
                if photos.count > 1 {
                    Text("Фото \(selectedIndex + 1) из \(photos.count)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(colors.text.opacity(0.75))
                        .accessibilityIdentifier("gallery-position")
                        .accessibilityAdjustableAction { direction in
                            switch direction {
                            case .increment: selectedIndex = min(selectedIndex + 1, photos.count - 1)
                            case .decrement: selectedIndex = max(selectedIndex - 1, 0)
                            @unknown default: break
                            }
                        }
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        authorLine(photo, colors: colors)
                        creditsButton(colors)
                    }
                    .fixedSize(horizontal: true, vertical: false)

                    VStack(alignment: .leading, spacing: 0) {
                        authorLine(photo, colors: colors)
                        creditsButton(colors)
                    }
                }
                .font(.footnote)
            }
        }
        .sheet(isPresented: $showsPhotoCredits) {
            if photos.indices.contains(selectedIndex) {
                PhotoCreditsView(photo: photos[selectedIndex])
            }
        }
    }

    private func page(_ photo: Attraction.Photo, colors: WanderlyStyle.Palette) -> some View {
        Group {
            if let image = photo.localImage {
                CroppedPhoto(image: image)
                    .accessibilityLabel(photo.caption ?? "Фотография места")
            } else {
                placeholder(colors)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func placeholder(_ colors: WanderlyStyle.Palette) -> some View {
        VStack(spacing: 6) {
            Image(systemName: "photo")
                .accessibilityHidden(true)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            Text("Фотографии пока нет")
                .multilineTextAlignment(.center)
        }
        .font(.subheadline)
        .foregroundStyle(colors.accent)
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(colors.accent.opacity(0.10))
    }

    @ViewBuilder
    private func authorLine(_ photo: Attraction.Photo, colors: WanderlyStyle.Palette) -> some View {
        if let author = photo.author {
            Text("Автор: \(author)")
                .foregroundStyle(colors.text.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("photo-author")
        }
    }

    private func creditsButton(_ colors: WanderlyStyle.Palette) -> some View {
        Button("О фотографии") { showsPhotoCredits = true }
            .fontWeight(.semibold)
            .foregroundStyle(colors.accent)
            .frame(minHeight: 44)
            .accessibilityIdentifier("photo-credits")
    }
}

struct PhotoCreditsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    let photo: Attraction.Photo
    @State private var showsProcessingDetails = false

    private var displayedCredit: String? {
        photo.credit?.components(separatedBy: .newlines)
            .map { $0 == "Own work" ? "Собственная работа автора" : $0 }
            .joined(separator: "\n")
    }

    var body: some View {
        let colors = WanderlyStyle.Palette(colorScheme)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let title = photo.title {
                        Text(title)
                            .font(.title3.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("photo-credit-title")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        if let author = photo.author {
                            Text("Автор: \(author)")
                                .accessibilityIdentifier("photo-credit-author")
                        }
                        if let license = photo.license {
                            if let url = photo.licenseURL {
                                Link("Лицензия \(license)", destination: url)
                                    .foregroundStyle(colors.accent)
                            } else {
                                Text("Лицензия \(license)")
                            }
                        }
                        if let url = photo.originalURL {
                            Link("Оригинал на Wikimedia Commons", destination: url)
                                .foregroundStyle(colors.accent)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(colors.card, in: .rect(cornerRadius: WanderlyStyle.cornerRadius))

                    if let displayedCredit {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Дополнительная атрибуция")
                                .font(.headline)
                                .accessibilityAddTraits(.isHeader)
                            Text(displayedCredit)
                                .accessibilityIdentifier("photo-attribution-details")
                        }
                    }

                    DisclosureGroup("Подробности обработки", isExpanded: $showsProcessingDetails) {
                        VStack(alignment: .leading, spacing: 8) {
                            if let modifications = photo.modifications {
                                Text(modifications)
                                    .accessibilityIdentifier("photo-modifications")
                            }
                            Text("В приложении отображается кадрированный вид.")
                        }
                        .font(.subheadline)
                        .foregroundStyle(colors.text.opacity(0.75))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 8)
                    }
                }
                .foregroundStyle(colors.text)
                .frame(maxWidth: 600, alignment: .leading)
                .padding(WanderlyStyle.pagePadding)
                .frame(maxWidth: .infinity)
            }
            .background(WanderlyStyle.background.ignoresSafeArea())
            .tint(colors.accent)
            .navigationTitle("О фотографии")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(WanderlyStyle.background, for: .navigationBar)
            .toolbarBackgroundVisibility(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
