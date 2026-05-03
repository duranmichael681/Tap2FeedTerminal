import SwiftUI

enum Theme {
    static let primary            = Color(hex: 0x0d631b)
    static let primaryContainer   = Color(hex: 0x2e7d32)
    static let primaryFixed       = Color(hex: 0xa3f69c)
    static let secondary          = Color(hex: 0x875200)
    static let secondaryContainer = Color(hex: 0xf89c00)
    static let tertiary           = Color(hex: 0x923357)
    static let error              = Color(hex: 0xba1a1a)

    static let background          = Color(hex: 0xf6faf6)
    static let surfaceLowest       = Color(hex: 0xffffff)
    static let surfaceLow          = Color(hex: 0xf1f5f1)
    static let surface             = Color(hex: 0xebefeb)
    static let surfaceHigh         = Color(hex: 0xe5e9e5)
    static let surfaceHighest      = Color(hex: 0xdfe3e0)

    static let onSurface          = Color(hex: 0x181d1a)
    static let onSurfaceVariant   = Color(hex: 0x40493d)
    static let outline            = Color(hex: 0x707a6c)
    static let outlineVariant     = Color(hex: 0xbfcaba)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8)  & 0xFF) / 255.0
        let b = Double( hex        & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
