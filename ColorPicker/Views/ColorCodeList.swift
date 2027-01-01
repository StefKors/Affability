//
//  ColorCodeList.swift
//  ColorPicker
//
//  Every format, one click away from the clipboard.
//

import SwiftUI

/// The colour in every format, as one block of code in the shape of the colour field above it.
struct ColorCodeList: View {
    let color: Color
    let alwaysAlpha: Bool

    /// Goes by the width and not by the code, or rows would change height while you drag.
    @State private var wraps = true

    private let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
    /// Room for `NSColor` with six decimals everywhere.
    private static let singleLineWidth: CGFloat = 484

    var body: some View {
        VStack(spacing: 0) {
            ForEach(ColorStyle.allCases, id: \.rawValue) { style in
                if style != ColorStyle.allCases.first {
                    Color.primary.opacity(0.1).frame(height: 1)
                }
                ColorCodeRow(name: style.rawValue, code: style.code(for: color, alwaysAlpha: alwaysAlpha), wraps: wraps) {
                    color.copyToPasteboard(style: style, alwaysAlpha: alwaysAlpha)
                }
            }
        }
        .onGeometryChange(for: Bool.self) { $0.size.width < Self.singleLineWidth } action: { wraps = $0 }
        // The same ground under every colour, so the syntax colours stay readable.
        .background(Color(nsColor: .textBackgroundColor).opacity(0.65))
        .clipShape(shape)
        .overlay { shape.strokeBorder(Color.primary.opacity(0.12)) }
    }
}

private struct ColorCodeRow: View {
    let name: String
    let code: ColorCode
    let wraps: Bool
    let copy: () -> Void

    @State private var isHovered = false
    /// When this was last copied, for as long as the confirmation shows.
    @State private var copiedAt: Date?
    @FocusState private var isFocused: Bool

    var body: some View {
        ColorCodeView(code: code, wraps: wraps)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color.primary.opacity(isHovered ? 0.05 : 0))
            .overlay(alignment: .bottomTrailing) {
                Button(action: copyAndConfirm) {
                    Image(systemName: copiedAt == nil ? "doc.on.doc" : "checkmark")
                        .contentTransition(.symbolEffect(.replace, options: .speed(3)))
                }
                .buttonStyle(CopyButtonStyle())
                .focused($isFocused)
                .padding(2.5)
                .opacity(isHovered || isFocused || copiedAt != nil ? 1 : 0)
                .animation(.easeOut(duration: 0.12), value: isHovered)
                .help("Copy")
            }
            // The button is a small target, so the rest of the row copies too.
            .contentShape(Rectangle())
            .onTapGesture(perform: copyAndConfirm)
            .onHover { isHovered = $0 }
            // One button for VoiceOver, which cannot hover.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Copy \(name)")
            .accessibilityValue(code.text)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, copyAndConfirm)
            .task(id: copiedAt) {
                guard copiedAt != nil, (try? await Task.sleep(for: .seconds(1.2))) != nil else { return }
                copiedAt = nil
            }
    }

    private func copyAndConfirm() {
        copy()
        copiedAt = .now
        AccessibilityNotification.Announcement("Copied").post()
    }
}

private struct CopyButtonStyle: ButtonStyle {
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        configuration.label
            .font(.system(size: 11, weight: .medium))
            .frame(width: 24, height: 18)
            .background(Color.primary.opacity(configuration.isPressed ? 0.22 : isHovered ? 0.14 : 0.07), in: shape)
            // Solid, because a long line of code may end underneath.
            .background(Color(nsColor: .textBackgroundColor), in: shape)
            .contentShape(shape)
            .onHover { isHovered = $0 }
    }
}

/// Code with syntax colours.
struct ColorCodeView: View {
    let code: ColorCode
    /// Breaks an initializer after its second argument.
    var wraps = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if wraps, code.arguments.count > 2, code.arguments[0].label != nil {
                VStack(alignment: .leading, spacing: 1) {
                    Text(highlighted(code.arguments[..<2], opens: true, closes: false))
                    Text(AttributedString("  ") + highlighted(code.arguments[2...], opens: false, closes: true))
                }
            } else {
                Text(highlighted(code.arguments[...], opens: true, closes: true))
            }
        }
        .font(.system(size: 10.5, design: .monospaced))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private func highlighted(_ arguments: ArraySlice<ColorCode.Argument>, opens: Bool, closes: Bool) -> AttributedString {
        let syntax = colorScheme == .dark ? SyntaxColors.dark : .light
        var text = AttributedString()
        func add(_ part: String, _ color: Color = .primary) {
            var run = AttributedString(part)
            run.foregroundColor = color
            text += run
        }
        if opens, !code.name.isEmpty {
            add(code.name, syntax.name)
            add("(")
        }
        for index in arguments.indices {
            if let label = arguments[index].label {
                add(label, syntax.label)
                add(": ")
            }
            add(arguments[index].value, syntax.value)
            if index < code.arguments.count - 1 { add(index == arguments.indices.last ? "," : ", ") }
        }
        if closes, !code.name.isEmpty { add(")") }
        return text
    }
}

/// Red, blue and green like before, but dark or light enough to read as small text.
private struct SyntaxColors {
    let name: Color
    let label: Color
    let value: Color

    static let light = SyntaxColors(name: Color(hex: "#B3201B"), label: Color(hex: "#1B4FC4"), value: Color(hex: "#17682F"))
    static let dark = SyntaxColors(name: Color(hex: "#FF8F88"), label: Color(hex: "#8FBCFF"), value: Color(hex: "#86DF9C"))
}
