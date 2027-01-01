//
//  PickerPanel.swift
//  ColorPicker
//
//  Changes the colour and copies it. The window itself is the swatch.
//

import SwiftUI

struct PickerPanel: View {
    enum Placement {
        /// Next to the history.
        case side
        /// Below the history, for a window too narrow to have a side.
        case bottom
    }

    static let sideWidth: CGFloat = 300

    let placement: Placement
    @ObservedObject var editor: ColorEditor
    @EnvironmentObject private var model: MyAppDelegate

    var body: some View {
        switch placement {
        case .side:
            ViewThatFits(in: .vertical) {
                controls(fieldHeight: 180)
                controls(fieldHeight: 110)
                ScrollView { controls(fieldHeight: 110) }
                    .scrollIndicators(.never)
                    .clipShape(PanelSurface.shape)
            }
            .frame(width: Self.sideWidth)
            .modifier(PanelSurface())
        case .bottom:
            controls(fieldHeight: 90).modifier(PanelSurface())
        }
    }

    private func controls(fieldHeight: CGFloat) -> some View {
        VStack(spacing: 14) {
            SaturationBrightnessField(value: $editor.value, onCommit: model.finishTuning)
                .frame(height: fieldHeight)

            VStack(spacing: 10) {
                ColorStrip(label: "Hue", value: $editor.value.hue, handleColor: Color(hue: editor.value.hue, saturation: 1, brightness: 1), onCommit: model.finishTuning) {
                    HueTrack()
                }
                ColorStrip(label: "Opacity", value: $editor.value.opacity, handleColor: editor.value.opaqueColor, onCommit: model.finishTuning) {
                    OpacityTrack(color: editor.value.opaqueColor)
                }
            }

            ColorFields(value: $editor.value, onCommit: model.finishTuning, onEnterColor: model.keepEnteredColor)

            ColorCodeList(color: editor.color, alwaysAlpha: model.showAlpha)
        }
        .padding(14)
    }
}

private struct PanelSurface: ViewModifier {
    static let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: Self.shape)
        } else {
            content
                .background(.regularMaterial, in: Self.shape)
                .overlay { Self.shape.strokeBorder(.separator) }
        }
    }
}

#Preview("Side") {
    let model = MyAppDelegate()
    PickerPanel(placement: .side, editor: model.editor)
        .environmentObject(model)
        .scenePadding()
}

#Preview("Bottom") {
    let model = MyAppDelegate()
    PickerPanel(placement: .bottom, editor: model.editor)
        .environmentObject(model)
        .frame(width: 320)
        .scenePadding()
}
