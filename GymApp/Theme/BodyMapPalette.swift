import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// CLAUDE  Date 12/17/2026
// The body map's 4-step band ramp (science_based_programming.md 3.4 and 5.3), built from the
// ACTIVE THEME so it fits every shop theme in light and dark: "not trained" is a neutral gray,
// then low, close and on target are the theme's accent at rising strength over its surface.
// Fills are OPAQUE blends (not opacity) so the rectus femoris strip drawn over the vasti
// does not let the quads color show through. Side effect: none, colors resolve at draw time.
extension AppTheme {
    func bodyMapFill(for band: FrequencyBand) -> Color {
        switch band {
        case .notTrained: return Self.bodyMapBlend(Color(.systemGray), into: surface, amount: 0.24)
        case .low:        return Self.bodyMapBlend(accent, into: surface, amount: 0.38)
        case .close:      return Self.bodyMapBlend(accent, into: surface, amount: 0.66)
        case .onTarget:   return Self.bodyMapBlend(accent, into: surface, amount: 0.95)
        }
    }

    // CLAUDE  Date 12/23/2026
    // Black or white text for a label sitting ON a band's fill, whichever contrasts more. Needed
    // because the fill runs from gray to full accent, and shop accents range from pastel to dark.
    func bodyMapText(on band: FrequencyBand) -> Color {
        #if canImport(UIKit)
        let fill = UIColor(bodyMapFill(for: band))
        return Color(UIColor { traits in
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            fill.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
            func linear(_ c: CGFloat) -> CGFloat {
                let c = min(max(c, 0), 1)
                return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            let luminance = 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
            // 0.179 is where black and white give equal contrast (WCAG).
            return luminance > 0.179 ? .black : .white
        })
        #else
        return .primary
        #endif
    }

    /// The head, hands, feet and other parts that are not muscle zones. Fainter than any band.
    var bodyMapNeutralFill: Color {
        Self.bodyMapBlend(Color(.systemGray), into: surface, amount: 0.12)
    }

    /// Thin outline drawn on every part so neighbouring zones of the same band stay separate.
    var bodyMapOutline: Color {
        Self.bodyMapBlend(Color(.label), into: surface, amount: 0.35)
    }

    /// `top` mixed into `base` by `amount` (0 = all base, 1 = all top), resolved per appearance.
    private static func bodyMapBlend(_ top: Color, into base: Color, amount: CGFloat) -> Color {
        #if canImport(UIKit)
        return Color(UIColor { traits in
            var t: (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) = (0, 0, 0, 0)
            var b = t
            UIColor(top).resolvedColor(with: traits).getRed(&t.r, green: &t.g, blue: &t.b, alpha: &t.a)
            UIColor(base).resolvedColor(with: traits).getRed(&b.r, green: &b.g, blue: &b.b, alpha: &b.a)
            return UIColor(red: b.r + (t.r - b.r) * amount,
                           green: b.g + (t.g - b.g) * amount,
                           blue: b.b + (t.b - b.b) * amount,
                           alpha: 1)
        })
        #else
        return top.opacity(Double(amount))
        #endif
    }
}
