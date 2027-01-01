//
//  ColorCode.swift
//  ColorPicker
//

import SwiftUI

/// One colour written as code. What the app shows and what it copies both come from here.
struct ColorCode: Equatable {
    struct Argument: Equatable {
        var label: String?
        var value: String
    }

    /// Empty for hex, which is a bare value.
    let name: String
    let arguments: [Argument]

    var text: String {
        let list = arguments.map { argument in
            argument.label.map { "\($0): \(argument.value)" } ?? argument.value
        }.joined(separator: ", ")
        return name.isEmpty ? list : "\(name)(\(list))"
    }
}

extension ColorStyle {
    /// Opacity is left out of a solid colour unless `alwaysAlpha` asks for it. `NSColor` and `UIColor`
    /// have no initializer without it.
    func code(for color: Color, alwaysAlpha: Bool = false) -> ColorCode {
        let parts = color.sRGBParts
        let withAlpha = alwaysAlpha || parts[3] < 1
        switch self {
        case .Hex:
            return ColorCode(name: "", arguments: [.init(value: "#" + color.toHex(alpha: withAlpha))])
        case .rgb:
            let values = parts.prefix(3).map { ColorCode.Argument(value: String(Int(($0 * 255).rounded()))) }
            return ColorCode(name: withAlpha ? "rgba" : "rgb", arguments: values + (withAlpha ? [.init(value: num(parts[3]))] : []))
        case .SwiftUI, .NSColor, .UIColor:
            var arguments = zip(["red", "green", "blue"], parts).map { ColorCode.Argument(label: $0, value: num($1)) }
            if self == .SwiftUI {
                if withAlpha { arguments.append(.init(label: "opacity", value: num(parts[3]))) }
            } else {
                arguments.append(.init(label: "alpha", value: num(parts[3])))
            }
            return ColorCode(name: rawValue, arguments: arguments)
        }
    }
}

extension Color {
    /// Reads what someone may type or paste: `#F80`, `F2784B`, `#F2784B80`, `242, 120, 75`, `rgb(…)`
    /// and every code this app copies. A code that says nothing about opacity gets `opacity`.
    init?(code: String, opacity: Double = 1) {
        let text = code.trimmingCharacters(in: .whitespacesAndNewlines)

        var hex = text.hasPrefix("#") ? String(text.dropFirst()) : text
        if !hex.isEmpty, hex.allSatisfy({ $0.isASCII && $0.isHexDigit }) {
            if hex.count == 3 || hex.count == 4 { hex = hex.map { "\($0)\($0)" }.joined() }
            guard hex.count == 6 || hex.count == 8 else { return nil }
            let rgba = hex.toRGBA()
            self.init(parts: [rgba.r, rgba.g, rgba.b, hex.count == 8 ? rgba.alpha : opacity])
            return
        }

        let open = text.firstIndex(of: "(")
        let name = open.map { text[..<$0].trimmingCharacters(in: .whitespaces).lowercased() }
        guard [nil, "color", "nscolor", "uicolor", "rgb", "rgba"].contains(name) else { return nil }

        let list = open.map { text[$0...] } ?? text[...]
        let numbers = list.matches(of: /(-?\d*\.?\d+)(%?)/).compactMap { match in
            Double(match.1).map { (value: $0, isPercent: !match.2.isEmpty) }
        }
        guard numbers.count == 3 || numbers.count == 4 else { return nil }

        // CSS counts to 255. The Apple initializers count to 1.
        let limit = name == nil || name?.hasPrefix("rgb") == true ? 255.0 : 1
        var parts = numbers.prefix(3).map { CGFloat($0.value / ($0.isPercent ? 100 : limit)) }
        parts.append(numbers.count == 4 ? numbers[3].value / (numbers[3].isPercent ? 100 : 1) : opacity)
        guard parts.allSatisfy({ (0...1).contains($0) }) else { return nil }
        self.init(parts: parts)
    }
}
