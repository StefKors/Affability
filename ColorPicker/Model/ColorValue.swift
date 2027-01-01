//
//  ColorValue.swift
//  ColorPicker
//

import SwiftUI

/// A colour the way the picker edits it. Every part is 0...1, in sRGB.
struct ColorValue: Equatable {
    var hue: Double
    var saturation: Double
    var brightness: Double
    var opacity: Double

    /// Grey has no hue and black has no saturation either. Those come from `previous`, so the handles
    /// stay where they are when a colour passes through grey or black.
    init(_ color: Color, keeping previous: ColorValue? = nil) {
        let parts = color.sRGBParts
        let resolved = NSColor(srgbRed: parts[0], green: parts[1], blue: parts[2], alpha: parts[3])
        brightness = resolved.brightnessComponent
        opacity = parts[3]
        saturation = brightness == 0 ? previous?.saturation ?? 0 : resolved.saturationComponent
        hue = brightness == 0 || resolved.saturationComponent == 0 ? previous?.hue ?? 0 : resolved.hueComponent
    }

    var color: Color {
        Color(nsColor: NSColor(colorSpace: .sRGB, hue: hue, saturation: saturation, brightness: brightness, alpha: opacity))
    }

    /// Without opacity, for the handle and the end of the opacity strip.
    var opaqueColor: Color {
        var copy = self
        copy.opacity = 1
        return copy.color
    }
}

/// The colour on screen while it is being changed. Separate from the app's settings, so a drag only
/// redraws what shows the colour and only its end result is saved.
@MainActor final class ColorEditor: ObservableObject {
    @Published var value = ColorValue(.black)

    var color: Color { value.color }
}
