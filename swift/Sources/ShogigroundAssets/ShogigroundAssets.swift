import Foundation

/// Provides access to the Shogiground asset bundle.
///
/// Pass `ShogigroundAssets.bundle` when loading board textures or piece images:
/// ```swift
/// Image("board_kaya1", bundle: ShogigroundAssets.bundle)
/// Image("piece_standard_ryoko_1kanji_up_pawn", bundle: ShogigroundAssets.bundle)
/// ```
///
/// Asset naming conventions, after the files in `assets/` with `-` replaced by `_`:
/// - Board textures: `board_{file}`.
/// - Piece images: `piece_{variant}_{set}_{file}`, where `variant` is `standard`,
///   `chushogi`, `kyotoshogi` or `dobutsu`, and `file` is `up_{role}` or
///   `down_{role}` (`tama` is the king of sente), with a `sente_` or `gote_`
///   prefix in the sets whose art differs per side.
public enum ShogigroundAssets {
    /// The resource bundle containing all Shogiground board textures and piece images.
    public static let bundle = Bundle.module
}
