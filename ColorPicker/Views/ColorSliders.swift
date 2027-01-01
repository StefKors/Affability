//
//  ColorSliders.swift
//  ColorPicker
//
//  The parts of the picker you drag: a field for saturation and brightness, and strips for hue and opacity.
//

import SwiftUI

/// Across is saturation, up is brightness.
struct SaturationBrightnessField: View {
    @Binding var value: ColorValue
    let onCommit: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(hue: value.hue, saturation: 1, brightness: 1))
                .overlay {
                    LinearGradient(colors: [.white, .white.opacity(0)], startPoint: .leading, endPoint: .trailing)
                    LinearGradient(colors: [.black.opacity(0), .black], startPoint: .top, endPoint: .bottom)
                }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.12))
                }
                .overlay {
                    ColorHandle(color: value.opaqueColor, isFocused: isFocused)
                        .position(x: value.saturation * size.width, y: (1 - value.brightness) * size.height)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            isFocused = true
                            value.saturation = (drag.location.x / size.width).clamped
                            value.brightness = 1 - (drag.location.y / size.height).clamped
                        }
                        .onEnded { _ in onCommit() }
                )
        }
        .arrowKeys(isFocused: $isFocused) { x, y in
            value.saturation = (value.saturation + x).clamped
            value.brightness = (value.brightness + y).clamped
            onCommit()
        }
        .accessibilityRepresentation {
            VStack {
                Slider(value: committing(\.saturation)) { Text("Saturation") }
                Slider(value: committing(\.brightness)) { Text("Brightness") }
            }
        }
    }

    private func committing(_ part: WritableKeyPath<ColorValue, Double>) -> Binding<Double> {
        Binding { value[keyPath: part] } set: { value[keyPath: part] = $0; onCommit() }
    }
}

/// A strip for one part of the colour.
struct ColorStrip<Track: View>: View {
    let label: LocalizedStringKey
    @Binding var value: Double
    let handleColor: Color
    let onCommit: () -> Void
    @ViewBuilder let track: Track

    @FocusState private var isFocused: Bool
    private let height: CGFloat = 16

    var body: some View {
        GeometryReader { proxy in
            // The handle stays inside the strip at both ends.
            let travel = max(proxy.size.width - height, 1)
            track
                .clipShape(Capsule())
                .overlay { Capsule().strokeBorder(Color.primary.opacity(0.12)) }
                .overlay {
                    ColorHandle(color: handleColor, isFocused: isFocused)
                        .position(x: height / 2 + value * travel, y: height / 2)
                }
                .contentShape(Rectangle().inset(by: -4))
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            isFocused = true
                            value = ((drag.location.x - height / 2) / travel).clamped
                        }
                        .onEnded { _ in onCommit() }
                )
        }
        .frame(height: height)
        .arrowKeys(isFocused: $isFocused) { x, y in
            value = (value + x + y).clamped
            onCommit()
        }
        .accessibilityRepresentation {
            Slider(value: Binding { value } set: { value = $0; onCommit() }) { Text(label) }
        }
    }
}

struct HueTrack: View {
    private static let colors = (0...12).map { Color(hue: Double($0) / 12, saturation: 1, brightness: 1) }

    var body: some View {
        LinearGradient(colors: Self.colors, startPoint: .leading, endPoint: .trailing)
    }
}

struct OpacityTrack: View {
    let color: Color

    var body: some View {
        Checkerboard(side: 8)
        .overlay {
            LinearGradient(colors: [color.opacity(0), color], startPoint: .leading, endPoint: .trailing)
        }
    }
}

/// What shows through a colour that is not solid.
struct Checkerboard: View {
    let side: CGFloat

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
            var squares = Path()
            for row in 0..<Int((size.height / side).rounded(.up)) {
                for column in stride(from: row % 2, to: Int((size.width / side).rounded(.up)), by: 2) {
                    squares.addRect(CGRect(x: CGFloat(column) * side, y: CGFloat(row) * side, width: side, height: side))
                }
            }
            context.fill(squares, with: .color(Color(white: 0.8)))
        }
    }
}

/// Shows the colour it points at. A white ring reads on dark colours and its dark edge on light ones.
private struct ColorHandle: View {
    let color: Color
    let isFocused: Bool

    var body: some View {
        Circle()
            .fill(color)
            .overlay { Circle().strokeBorder(.white, lineWidth: 3) }
            .overlay { Circle().strokeBorder(.black.opacity(0.3), lineWidth: 0.5) }
            .frame(width: 20, height: 20)
            .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
            .background {
                if isFocused {
                    Circle().fill(.black.opacity(0.55)).padding(-2)
                }
            }
    }
}

private extension View {
    /// Arrows move by 1%, or by 10% with Shift.
    func arrowKeys(isFocused: FocusState<Bool>.Binding, move: @escaping (_ x: Double, _ y: Double) -> Void) -> some View {
        focusable(interactions: .edit)
            .focused(isFocused)
            .focusEffectDisabled()
            .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow], phases: [.down, .repeat]) { press in
                let step = press.modifiers.contains(.shift) ? 0.1 : 0.01
                switch press.key {
                case .leftArrow: move(-step, 0)
                case .rightArrow: move(step, 0)
                case .upArrow: move(0, step)
                default: move(0, -step)
                }
                return .handled
            }
    }
}

private extension Double {
    var clamped: Double { min(max(self, 0), 1) }
}

private extension CGFloat {
    var clamped: Double { Double(self).clamped }
}
