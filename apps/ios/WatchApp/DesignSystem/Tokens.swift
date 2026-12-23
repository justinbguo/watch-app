import SwiftUI

/// Compatibility facade over `AppTheme`. Prefer `AppTheme` in new code.
enum Tokens {
    typealias Color = AppTheme.Color
    typealias Typography = AppTheme.Typography
    typealias Tracking = AppTheme.Tracking
    typealias Space = AppTheme.Space
    typealias Radius = AppTheme.Radius
    typealias Stroke = AppTheme.Stroke
    typealias Motion = AppTheme.Motion
    typealias TapTarget = AppTheme.TapTarget
    typealias Layout = AppTheme.Layout
    typealias SoftEnamel = AppTheme.SoftEnamel
    typealias HairlineGhost = AppTheme.HairlineGhost
    typealias InviteTray = AppTheme.InviteTray
}
