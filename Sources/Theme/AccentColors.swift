import SwiftUI

// Matches the real Nextlayer3D brand colors used across the website and
// Nextlayer3D-iOS, so Mochi feels like it belongs to the same family of
// apps rather than inventing its own palette.
enum AccentColors {
    static let nlGreen = Color(red: 0x22 / 255, green: 0xC5 / 255, blue: 0x5E / 255)
    static let nlSky = Color(red: 0x38 / 255, green: 0xBD / 255, blue: 0xF8 / 255)
    static let nlPurple = Color(red: 0xA8 / 255, green: 0x55 / 255, blue: 0xF7 / 255)

    static let nlGreenSkyGradient = LinearGradient(
        colors: [nlGreen, nlSky],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}
