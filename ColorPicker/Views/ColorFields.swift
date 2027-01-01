//
//  ColorFields.swift
//  ColorPicker
//
//  The parts of the picker you type in.
//

import SwiftUI

struct ColorFields: View {
    @Binding var value: ColorValue
    /// For a change to one number.
    let onCommit: () -> Void
    /// For a whole colour, which is worth keeping by itself.
    let onEnterColor: () -> Void

    var body: some View {
        let parts = value.color.sRGBParts
        HStack(spacing: 6) {
            ValueField(label: "Hex", name: "Hex", help: "Type or paste a hex value, rgb() or a colour initializer", text: "#" + value.color.toHex()) { text in
                enter(text)
            }
            .frame(width: 78)

            channel("R", name: "Red", help: "Red, 0 to 255", index: 0, parts: parts)
            channel("G", name: "Green", help: "Green, 0 to 255", index: 1, parts: parts)
            channel("B", name: "Blue", help: "Blue, 0 to 255", index: 2, parts: parts)

            ValueField(label: "A", name: "Opacity", help: "Opacity, 0 to 100%", text: "\(Int((value.opacity * 100).rounded()))%", range: 0...100) { text in
                guard let number = Self.number(text, in: 0...100) else { return false }
                value.opacity = number / 100
                onCommit()
                return true
            }
        }
    }

    private func channel(_ label: String, name: LocalizedStringKey, help: LocalizedStringKey, index: Int, parts: [CGFloat]) -> some View {
        ValueField(label: label, name: name, help: help, text: String(Int((parts[index] * 255).rounded())), range: 0...255) { text in
            // A whole colour pasted here is clear enough too.
            if let number = Self.number(text, in: 0...255) {
                var changed = parts
                changed[index] = number / 255
                value = ColorValue(Color(parts: changed), keeping: value)
                onCommit()
                return true
            }
            return enter(text)
        }
    }

    private func enter(_ text: String) -> Bool {
        guard let color = Color(code: text, opacity: value.opacity) else { return false }
        value = ColorValue(color, keeping: value)
        onEnterColor()
        return true
    }

    private static func number(_ text: String, in range: ClosedRange<Double>) -> Double? {
        let digits = text.trimmingCharacters(in: CharacterSet(charactersIn: " %"))
        return Double(digits).flatMap { range.contains($0) ? $0 : nil }
    }
}

/// A small text field that applies on Return or when it loses focus, and goes back to the last good
/// value when it cannot read what was typed.
private struct ValueField: View {
    let label: String
    /// What VoiceOver says instead of the letter.
    let name: LocalizedStringKey
    let help: LocalizedStringKey
    let text: String
    /// Up and down arrows step through this range.
    var range: ClosedRange<Int>?
    let submit: (String) -> Bool

    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 3) {
            TextField(label, text: $draft)
                .accessibilityLabel(name)
                .textFieldStyle(.plain)
                .labelsHidden()
                .multilineTextAlignment(.center)
                .font(.system(size: 11, design: .monospaced))
                .focused($isFocused)
                .padding(.horizontal, 3)
                .frame(height: 24)
                .background(Color.primary.opacity(isFocused ? 0.12 : 0.08), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.primary.opacity(isFocused ? 0.7 : 0), lineWidth: 1.5)
                }
                .onSubmit { apply(beeps: true) }
                .onExitCommand {
                    draft = text
                    isFocused = false
                }
                .onKeyPress(keys: [.upArrow, .downArrow], phases: [.down, .repeat], action: step)

            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(Color.primary.opacity(0.7))
                .accessibilityHidden(true)
        }
        .help(help)
        .accessibilityElement(children: .contain)
        .onChange(of: text, initial: true) { draft = text }
        .onChange(of: isFocused) { if !isFocused { apply(beeps: false) } }
    }

    private func apply(beeps: Bool) {
        guard draft != text else { return }
        if !submit(draft), beeps { NSSound.beep() }
        // Accepted text comes back through `text`, written the app's way.
        draft = text
    }

    private func step(_ press: KeyPress) -> KeyPress.Result {
        guard let range, let current = Int(draft.trimmingCharacters(in: CharacterSet(charactersIn: " %"))) else { return .ignored }
        let amount = (press.modifiers.contains(.shift) ? 10 : 1) * (press.key == .upArrow ? 1 : -1)
        _ = submit(String(min(max(current + amount, range.lowerBound), range.upperBound)))
        return .handled
    }
}
