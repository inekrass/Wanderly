import SwiftUI

enum WanderlyStyle {
    static let background = Color("WanderlyBackground")
    static let pagePadding: CGFloat = 20
    static let rowSpacing: CGFloat = 12
    static let cornerRadius: CGFloat = 12

    struct Palette {
        let text: Color
        let accent: Color
        let secondary: Color
        let card: Color

        init(_ scheme: ColorScheme) {
            if scheme == .dark {
                text = Color(red: 0.94, green: 0.94, blue: 0.91)
                accent = Color(red: 0.64, green: 0.79, blue: 0.70)
                secondary = Color(red: 0.68, green: 0.72, blue: 0.68)
                card = Color(red: 0.16, green: 0.18, blue: 0.16)
            } else {
                text = Color(red: 36 / 255, green: 40 / 255, blue: 36 / 255)
                accent = Color(red: 54 / 255, green: 91 / 255, blue: 73 / 255)
                secondary = Color(red: 119 / 255, green: 125 / 255, blue: 118 / 255)
                card = .white
            }
        }
    }
}
