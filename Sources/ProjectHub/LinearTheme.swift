import AppKit
import SwiftUI

enum BraunTheme {
    private static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }

    private static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> NSColor {
        NSColor(calibratedRed: r, green: g, blue: b, alpha: a)
    }

    static let bgCanvas = adaptive(
        light: rgb(0.969, 0.961, 0.941), // #F7F5F0
        dark:  rgb(0.078, 0.078, 0.071)  // #141412
    )
    static let bgSidebar = adaptive(
        light: rgb(0.925, 0.914, 0.886), // #ECE9E2
        dark:  rgb(0.102, 0.098, 0.090)  // #1A1917
    )
    static let bgHeader = adaptive(
        light: rgb(0.918, 0.906, 0.878), // #EAE7E0
        dark:  rgb(0.114, 0.110, 0.098)  // #1D1C19
    )
    static let bgCard = adaptive(
        light: rgb(0.953, 0.945, 0.925), // #F3F1EC
        dark:  rgb(0.094, 0.090, 0.082)  // #181715
    )
    static let bgElevated = adaptive(
        light: rgb(0.980, 0.973, 0.957), // #FAF8F4
        dark:  rgb(0.137, 0.133, 0.122)  // #23221F
    )
    static let bgSelected = adaptive(
        light: rgb(0.106, 0.102, 0.090), // #1B1A17 (Charcoal on light)
        dark:  rgb(0.918, 0.906, 0.878)  // #EAE7E0 (Warm Ivory on dark)
    )
    static let bgRowSelected = adaptive(
        light: rgb(0.937, 0.918, 0.878), // #EFEAE0
        dark:  rgb(0.157, 0.145, 0.125)  // #282520
    )
    static let border = adaptive(
        light: rgb(0.835, 0.816, 0.773), // #D5D0C5
        dark:  rgb(0.184, 0.176, 0.161)  // #2F2D29
    )
    static let borderSubtle = adaptive(
        light: rgb(0.898, 0.878, 0.839), // #E5E0D6
        dark:  rgb(0.137, 0.133, 0.122)  // #23221F
    )
    static let accent = adaptive(
        light: rgb(0.910, 0.365, 0.149), // #E85D26
        dark:  rgb(0.941, 0.396, 0.176)  // #F0652D
    )
    static let textPrimary = adaptive(
        light: rgb(0.106, 0.102, 0.090), // #1B1A17
        dark:  rgb(0.929, 0.918, 0.890)  // #EDEAE3
    )
    static let textSecondary = adaptive(
        light: rgb(0.361, 0.345, 0.310), // #5C584F
        dark:  rgb(0.671, 0.651, 0.612)  // #ABA69C
    )
    static let textMuted = adaptive(
        light: rgb(0.522, 0.502, 0.459), // #858075
        dark:  rgb(0.459, 0.439, 0.408)  // #757068
    )
    static let textOnDark = adaptive(
        light: rgb(0.969, 0.961, 0.941), // #F7F5F0 (on dark charcoal row)
        dark:  rgb(0.078, 0.078, 0.071)  // #141412 (on warm ivory row)
    )
}
