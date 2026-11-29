import SwiftUI

/// Bảng ký hiệu theo loại khối, mỗi bước một câu. 3×3: 18 bước mặt + 9 bước xoay cả khối. Pyraminx: vặn góc (chữ hoa),
/// vặn đỉnh nhỏ (chữ thường), xoay cả khối (`[U]`…); `'` = ngược chiều.
struct GuideNotationSheet: View {
    var kind: PuzzleKind = .cube3
    @Environment(\.dismiss) private var dismiss

    struct Section: Identifiable {
        let title: String
        let moves: [PuzzleMove]
        var id: String { title }
    }

    static func sections(_ kind: PuzzleKind) -> [Section] {
        switch kind {
        case .cube3:
            return [Section(title: String(localized: "Turning one side"), moves: CubeMove.faceMoves.map(PuzzleMove.cube)),
                    Section(title: String(localized: "Turning the whole cube"),
                            moves: CubeMove.rotations.map(PuzzleMove.cube))]
        case .pyraminx:
            return [Section(title: String(localized: "Turning a corner (two layers)"),
                            moves: PyraMove.bigMoves.map(PuzzleMove.pyra)),
                    Section(title: String(localized: "Twisting a small tip"), moves: PyraMove.tipMoves.map(PuzzleMove.pyra)),
                    Section(title: String(localized: "Turning the whole puzzle"),
                            moves: PyraMove.rotations.map(PuzzleMove.pyra))]
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(Self.sections(kind)) { s in
                    SwiftUI.Section(s.title) { rows(s.moves) }
                }
            }
            .navigationTitle("Move notation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .trackScreen("guide_notation")
    }

    private func rows(_ moves: [PuzzleMove]) -> some View {
        ForEach(moves, id: \.self) { m in
            HStack(spacing: 14) {
                Text(verbatim: m.notation)
                    .scaledFont(size: 20, weight: .black, design: .rounded)
                    .foregroundColor(DSColor.accent)
                    .frame(width: 52, alignment: .leading)
                Text(GuideText.sentence(m))
                    .scaledFont(size: 16, weight: .medium, design: .rounded)
                    .foregroundColor(DSColor.textPrimary)
            }
        }
    }
}
