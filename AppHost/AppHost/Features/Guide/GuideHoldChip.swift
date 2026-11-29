import SwiftUI

/// Chip "Hold: … on top, … facing you" với hai chấm màu thật của khối.
struct GuideHoldChip: View {
    let hold: PuzzleHold
    let palette: CubePalette

    private var colors: (CubeColor, CubeColor) {
        switch hold {
        case let .cube(top, front): return (top, front)
        case let .pyra(bottom, front): return (bottom, front)
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                dot(colors.0)
                dot(colors.1)
            }
            Text(GuideText.hold(hold, palette: palette))
                .scaledFont(size: 15, weight: .bold, design: .rounded)
                .foregroundColor(DSColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Capsule().fill(Color.white))
        .overlay(Capsule().strokeBorder(DSColor.accent.opacity(0.5), lineWidth: 1.5))
        .accessibilityElement(children: .combine)
    }

    private func dot(_ c: CubeColor) -> some View {
        let rgb = palette.rgb(c)
        return RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(Color(.sRGB, red: rgb.r, green: rgb.g, blue: rgb.b, opacity: 1))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.black.opacity(0.2)))
            .frame(width: 16, height: 16)
    }
}
