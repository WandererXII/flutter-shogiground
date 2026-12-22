import SwiftUI

/// Colours, background image, and piece set for a shogiboard theme.
///
/// Theme names and colour values mirror the Dart `ShogiboardTheme` enum and
/// `ShogiboardColorScheme` constants in `board_color_scheme.dart`. Board image
/// names map to assets in this package
/// (e.g. `"board_kaya1"` → `Image("board_kaya1", bundle: ShogigroundAssets.bundle)`).
public struct ShogiboardTheme {
    /// Colour of the board, visible if there is no board image.
    public let board: Color
    /// Colour of the grid lines.
    public let grid: Color
    /// Colour of every other square of checkered themes, `nil` otherwise.
    public let lightSquare: Color?
    public let lastMoveHighlight: Color
    /// Asset name for image-backed themes; `nil` means the theme uses solid colours.
    public let boardImageName: String?
    /// Asset name that replaces `boardImageName` when gote is at the bottom.
    public let flippedBoardImageName: String?
    public let pieceSet: String

    public static let defaultPieceSet = "ryoko_1kanji"
    public static let defaultThemeName = "natural"

    /// Returns the theme for the given Dart theme name and piece-set name.
    ///
    /// Unrecognised theme names fall back to the default natural theme.
    public static func from(themeName: String, pieceSet: String = defaultPieceSet) -> ShogiboardTheme {
        switch themeName {

            // Solid-colour themes
        case "orange":
            return .init(board: 0xF4BF57, pieceSet: pieceSet)
        case "blue":
            return .init(board: 0x617A8E, lightSquare: 0x99AEC2, pieceSet: pieceSet)
        case "gray":
            return .init(board: 0x878787, lightSquare: 0xD1D1D1, pieceSet: pieceSet)

            // Image-backed themes
        case "wood":
            return .init(board: 0xE0B060, boardImage: "board_wood", pieceSet: pieceSet)
        case "wood1":
            return .init(board: 0xE0B060, boardImage: "board_wood1", pieceSet: pieceSet)
        case "kaya1":
            return .init(board: 0xE0B060, boardImage: "board_kaya1", pieceSet: pieceSet)
        case "kaya2":
            return .init(board: 0xE0B060, boardImage: "board_kaya2", pieceSet: pieceSet)
        case "oak":
            return .init(board: 0xD0A060, boardImage: "board_oak", pieceSet: pieceSet)
        case "painting1":
            return .init(board: 0xD8C8A0, boardImage: "board_painting1", pieceSet: pieceSet)
        case "painting2":
            return .init(board: 0xD8C8A0, boardImage: "board_painting2", pieceSet: pieceSet)
        case "kinkaku":
            return .init(board: 0xD8C8A0, boardImage: "board_kinkaku", pieceSet: pieceSet)
        case "space":
            return .init(board: 0x202030, grid: 0xEEEEEE, boardImage: "board_space",
                         pieceSet: pieceSet)
        case "dobutsu":
            return .init(board: 0xC8E0A0, grid: 0xBB645C, boardImage: "board_dobutsu",
                         flippedBoardImage: "board_dobutsu_flip", pieceSet: pieceSet)
        case "dobutsuVariant":
            return .init(board: 0xC8E0A0, grid: 0xBB645C, boardImage: "board_v_dobutsu",
                         flippedBoardImage: "board_v_dobutsu_flip", pieceSet: pieceSet)

        default:  // "natural" and any unknown value
            return .init(board: 0xFFD890, pieceSet: pieceSet)
        }
    }

    // MARK: - Private

    private static let defaultLastMove =
        Color(red: 155 / 255, green: 199 / 255, blue: 0).opacity(0.41)

    private init(board: UInt,
                 grid: UInt = 0x000000,
                 lightSquare: UInt? = nil,
                 boardImage: String? = nil,
                 flippedBoardImage: String? = nil,
                 pieceSet: String) {
        self.board = Color(rgb: board)
        self.grid = Color(rgb: grid)
        self.lightSquare = lightSquare.map { Color(rgb: $0) }
        lastMoveHighlight = ShogiboardTheme.defaultLastMove
        boardImageName = boardImage
        flippedBoardImageName = flippedBoardImage
        self.pieceSet = pieceSet
    }
}

// MARK: - Color helper

extension Color {
    /// Initialises a colour from a 24-bit `0xRRGGBB` integer.
    init(rgb: UInt) {
        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        )
    }
}
