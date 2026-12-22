import SwiftUI

/// The app's own section icons (set A from the design canvas): round 1.8 strokes in the brand
/// color with one coral detail each, drawn on a 24-point grid so every part can move by itself.
///
/// Each icon plays a short animation when `trigger` changes (the section opens, the mouse passes
/// over it, an alert is waiting). With Reduce Motion on, the icons stay still.
enum SectionIconKind {
    case clients, prospects, birthdays, gifts
}

/// A section icon inside a page: plays once when it appears and again when the mouse passes over.
struct AnimatedSectionIcon: View {
    let kind: SectionIconKind
    var size: CGFloat = 18
    @State private var trigger = 0

    var body: some View {
        SectionIcon(kind: kind, size: size, trigger: trigger)
            .onAppear { trigger += 1 }
            .onHover { if $0 { trigger += 1 } }
    }
}

extension ContentUnavailableView where Label == SwiftUI.Label<Text, AnimatedSectionIcon>, Description == Text, Actions == EmptyView {
    /// Empty page with the section's own icon instead of an SF Symbol.
    init(_ title: String, section: SectionIconKind, description: Text) {
        self.init {
            SwiftUI.Label { Text(title) } icon: { AnimatedSectionIcon(kind: section, size: 48) }
        } description: {
            description
        }
    }
}

struct SectionIcon: View {
    let kind: SectionIconKind
    var size: CGFloat = 18
    var trigger: Int = 0

    @Environment(\.backgroundProminence) private var prominence
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// On a selected sidebar row the icon turns white, like the text next to it.
    private var colors: IconColors {
        prominence == .increased
            ? IconColors(main: .white, detail: Color(red: 1, green: 0.85, blue: 0.81))
            : IconColors(main: .brand, detail: .emphasis)
    }

    var body: some View {
        let grid = IconGrid(size: size, colors: colors, trigger: reduceMotion ? 0 : trigger)
        Group {
            switch kind {
            case .clients: ClientsGlyph(grid: grid)
            case .prospects: ProspectsGlyph(grid: grid)
            case .birthdays: BirthdaysGlyph(grid: grid)
            case .gifts: GiftsGlyph(grid: grid)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The gear next to "Ajustes", at the bottom of the sidebar: it turns a little when clicked.
struct SettingsGear: View {
    var trigger: Int = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        KeyframeAnimator(initialValue: 0.0, trigger: reduceMotion ? 0 : trigger) { angle in
            Image(systemName: "gearshape")
                .rotationEffect(.degrees(angle))
        } keyframes: { _ in
            KeyframeTrack {
                SpringKeyframe(70, duration: 0.3, spring: .snappy)
                SpringKeyframe(-8, duration: 0.2)
                SpringKeyframe(0, duration: 0.25)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Drawing

struct IconColors {
    let main: Color
    let detail: Color
}

/// What every glyph needs: its size, its colors and what starts its animation.
struct IconGrid {
    let size: CGFloat
    let colors: IconColors
    let trigger: Int

    /// Points per grid unit.
    var unit: CGFloat { size / 24 }
    var stroke: StrokeStyle { StrokeStyle(lineWidth: 1.8 * unit, lineCap: .round, lineJoin: .round) }

    /// An anchor given in grid coordinates.
    func anchor(_ x: CGFloat, _ y: CGFloat) -> UnitPoint { UnitPoint(x: x / 24, y: y / 24) }
}

/// A path written in the 24-point grid of the drawings, scaled to the frame.
private struct GridPath: Shape {
    let draw: @Sendable (inout Path) -> Void

    func path(in rect: CGRect) -> Path {
        var path = Path()
        draw(&path)
        let scale = min(rect.width, rect.height) / 24
        return path.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale))
    }
}

private extension Path {
    mutating func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }

    mutating func curve(_ c1x: CGFloat, _ c1y: CGFloat, _ c2x: CGFloat, _ c2y: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: c1x, y: c1y), control2: CGPoint(x: c2x, y: c2y))
    }

    mutating func move(_ x: CGFloat, _ y: CGFloat) { move(to: CGPoint(x: x, y: y)) }
    mutating func line(_ x: CGFloat, _ y: CGFloat) { addLine(to: CGPoint(x: x, y: y)) }
}

/// Values a glyph animates; each glyph says what they mean.
struct IconMotion {
    var a: CGFloat = 0
    var b: CGFloat = 0
    var c: CGFloat = 0
    var d: CGFloat = 0
}

/// A little hop: up, down, a smaller hop, rest (in grid units).
@KeyframeTrackContentBuilder<CGFloat>
private func hop(_ height: CGFloat, delay: Double = 0) -> some KeyframeTrackContent<CGFloat> {
    LinearKeyframe(0, duration: max(delay, 0.001))
    SpringKeyframe(-height, duration: 0.16, spring: .snappy)
    SpringKeyframe(0, duration: 0.14, spring: .snappy)
    SpringKeyframe(-height / 3, duration: 0.1)
    SpringKeyframe(0, duration: 0.12)
}

// MARK: - Clients: two people; they wave with a hop, one after the other.

private struct ClientsGlyph: View {
    let grid: IconGrid

    var body: some View {
        KeyframeAnimator(initialValue: IconMotion(), trigger: grid.trigger) { motion in
            ZStack {
                GridPath { p in
                    p.circle(9, 8.5, 3)
                    p.move(3.5, 19.5)
                    p.curve(3.5, 16.4, 6, 14.3, 9, 14.3)
                    p.curve(12, 14.3, 14.5, 16.4, 14.5, 19.5)
                }
                .stroke(grid.colors.main, style: grid.stroke)
                .offset(y: motion.a * grid.unit)
                GridPath { p in
                    p.circle(16.4, 9.2, 2.4)
                    p.move(15.6, 14.4)
                    p.curve(18.2, 14.7, 20.3, 16.5, 20.3, 19.5)
                }
                .stroke(grid.colors.detail, style: grid.stroke)
                .offset(y: motion.b * grid.unit)
            }
        } keyframes: { _ in
            KeyframeTrack(\.a) { hop(3) }
            KeyframeTrack(\.b) { hop(3, delay: 0.12) }
        }
    }
}

// MARK: - Prospects: keeping in touch. A chat bubble; the dots type in a wave and the spark flashes.

private struct ProspectsGlyph: View {
    let grid: IconGrid

    var body: some View {
        KeyframeAnimator(initialValue: IconMotion(), trigger: grid.trigger) { motion in
            ZStack {
                GridPath { p in
                    p.move(3.5, 7)
                    p.addArc(tangent1End: CGPoint(x: 3.5, y: 4.5), tangent2End: CGPoint(x: 6, y: 4.5), radius: 2.5)
                    p.addArc(tangent1End: CGPoint(x: 19, y: 4.5), tangent2End: CGPoint(x: 19, y: 7), radius: 2.5)
                    p.addArc(tangent1End: CGPoint(x: 19, y: 16), tangent2End: CGPoint(x: 16.5, y: 16), radius: 2.5)
                    p.line(10.5, 16)
                    p.line(6.5, 19.5)
                    p.line(6.5, 16)
                    p.addArc(tangent1End: CGPoint(x: 3.5, y: 16), tangent2End: CGPoint(x: 3.5, y: 13.5), radius: 2.5)
                    p.closeSubpath()
                }
                .stroke(grid.colors.main, style: grid.stroke)
                ForEach(Array([(7.9, motion.a), (11.25, motion.b), (14.6, motion.c)].enumerated()), id: \.offset) { _, dot in
                    GridPath { p in p.circle(dot.0, 10.3, 1.1) }
                        .fill(grid.colors.main)
                        .offset(y: dot.1 * grid.unit)
                }
                GridPath { p in
                    p.move(20.3, 1.6)
                    p.line(20.95, 3.2); p.line(22.55, 3.85); p.line(20.95, 4.5); p.line(20.3, 6.1)
                    p.line(19.65, 4.5); p.line(18.05, 3.85); p.line(19.65, 3.2)
                    p.closeSubpath()
                }
                .fill(grid.colors.detail)
                .scaleEffect(1 + motion.d * 0.5, anchor: grid.anchor(20.3, 3.85))
                .rotationEffect(.degrees(Double(motion.d) * 90), anchor: grid.anchor(20.3, 3.85))
            }
        } keyframes: { _ in
            KeyframeTrack(\.a) { hop(2.2) }
            KeyframeTrack(\.b) { hop(2.2, delay: 0.1) }
            KeyframeTrack(\.c) { hop(2.2, delay: 0.2) }
            KeyframeTrack(\.d) {
                LinearKeyframe(0, duration: 0.15)
                SpringKeyframe(1, duration: 0.18, spring: .snappy)
                SpringKeyframe(0, duration: 0.25, spring: .bouncy)
            }
        }
    }
}

// MARK: - Birthdays: a cake with a lit candle; the flame flickers and the cake hops.

private struct BirthdaysGlyph: View {
    let grid: IconGrid

    var body: some View {
        KeyframeAnimator(initialValue: IconMotion(), trigger: grid.trigger) { motion in
            ZStack {
                ZStack {
                    GridPath { p in
                        p.move(4, 20.5); p.line(20, 20.5)
                        p.move(5.5, 20.5); p.line(5.5, 13.5); p.line(18.5, 13.5); p.line(18.5, 20.5)
                        p.move(5.5, 16.6)
                        p.curve(6.9, 17.6, 8.3, 17.6, 9.7, 16.6)
                        p.curve(11.1, 15.6, 12.5, 15.6, 13.9, 16.6)
                        p.curve(15.3, 17.6, 16.7, 17.6, 18.5, 16.6)
                        p.move(12, 13.5); p.line(12, 9.9)
                    }
                    .stroke(grid.colors.main, style: grid.stroke)
                    GridPath { p in
                        p.move(12, 8.2)
                        p.curve(10.9, 7.2, 10.9, 5.8, 12, 4.4)
                        p.curve(13.1, 5.8, 13.1, 7.2, 12, 8.2)
                    }
                    .fill(grid.colors.detail)
                    .scaleEffect(x: 1, y: 1 + motion.a, anchor: grid.anchor(12, 8.2))
                    .rotationEffect(.degrees(Double(motion.b)), anchor: grid.anchor(12, 8.2))
                }
                .offset(y: motion.c * grid.unit)
            }
        } keyframes: { _ in
            KeyframeTrack(\.a) {
                LinearKeyframe(0.18, duration: 0.1)
                LinearKeyframe(-0.1, duration: 0.1)
                LinearKeyframe(0.12, duration: 0.1)
                LinearKeyframe(-0.05, duration: 0.1)
                LinearKeyframe(0.08, duration: 0.1)
                LinearKeyframe(0, duration: 0.1)
            }
            KeyframeTrack(\.b) {
                LinearKeyframe(-8, duration: 0.1)
                LinearKeyframe(7, duration: 0.1)
                LinearKeyframe(-5, duration: 0.1)
                LinearKeyframe(4, duration: 0.1)
                LinearKeyframe(0, duration: 0.1)
            }
            KeyframeTrack(\.c) { hop(1.5) }
        }
    }
}

// MARK: - Gifts: a box with a coral bow; the lid lifts, tilts and settles.

private struct GiftsGlyph: View {
    let grid: IconGrid

    var body: some View {
        KeyframeAnimator(initialValue: IconMotion(), trigger: grid.trigger) { motion in
            ZStack {
                GridPath { p in
                    p.move(5.5, 13.5); p.line(5.5, 20.5); p.line(18.5, 20.5); p.line(18.5, 13.5)
                    p.move(12, 13.5); p.line(12, 20.5)
                }
                .stroke(grid.colors.main, style: grid.stroke)
                ZStack {
                    GridPath { p in
                        p.addRect(CGRect(x: 4, y: 10, width: 16, height: 3.5))
                        p.move(12, 10); p.line(12, 13.5)
                    }
                    .stroke(grid.colors.main, style: grid.stroke)
                    GridPath { p in
                        p.move(12, 10)
                        p.curve(10.9, 7.2, 7, 6.2, 7, 8.7)
                        p.curve(7, 10, 9.8, 10, 12, 10)
                        p.move(12, 10)
                        p.curve(13.1, 7.2, 17, 6.2, 17, 8.7)
                        p.curve(17, 10, 14.2, 10, 12, 10)
                    }
                    .stroke(grid.colors.detail, style: grid.stroke)
                }
                .rotationEffect(.degrees(Double(motion.b)), anchor: grid.anchor(12, 11.75))
                .offset(y: motion.a * grid.unit)
            }
        } keyframes: { _ in
            KeyframeTrack(\.a) {
                SpringKeyframe(-3.5, duration: 0.16, spring: .snappy)
                SpringKeyframe(-2, duration: 0.12)
                SpringKeyframe(0, duration: 0.14, spring: .snappy)
                SpringKeyframe(-0.8, duration: 0.08)
                SpringKeyframe(0, duration: 0.1)
            }
            KeyframeTrack(\.b) {
                SpringKeyframe(-8, duration: 0.16, spring: .snappy)
                SpringKeyframe(5, duration: 0.12)
                SpringKeyframe(0, duration: 0.2, spring: .bouncy)
            }
        }
    }
}

#Preview {
    HStack(spacing: 18) {
        SectionIcon(kind: .clients, size: 44)
        SectionIcon(kind: .prospects, size: 44)
        SectionIcon(kind: .birthdays, size: 44)
        SectionIcon(kind: .gifts, size: 44)
    }
    .padding()
}
