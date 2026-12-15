import SwiftUI

extension View {
    /// The 1pt `hairline` edge on a floating material card (banner, starter card, empty-day
    /// card, armed bar). In light mode a `.regularMaterial` card on `canvas` has almost no edge of
    /// its own. `strokeBorder` draws inside the shape, so the card keeps its measured size, and it
    /// is decoration, so it carries no contrast target.
    func cardEdge(radius: CGFloat) -> some View {
        overlay(RoundedRectangle(cornerRadius: radius)
            .strokeBorder(ColorRole.hairline.color, lineWidth: Stroke.hairline))
    }
}
