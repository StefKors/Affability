//
//  ContentView.swift
//  ColorPicker
//
//  Created by Stef Kors on 14/02/2023.
//

import SwiftUI
import AppKit
import ViewToAppIconSet

struct ContentView: View {
    @EnvironmentObject private var model: MyAppDelegate
    @AppStorage("inspector") private var showPanel: Bool = true
    @State private var isNarrow = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Below this width the panel would leave too little of the history, so it moves to the bottom.
    private static let narrowWidth: CGFloat = 600
    private static let panelMargin: CGFloat = 10

    var body: some View {
        ZStack {
            // Colours the full background
            EditedColor(editor: model.editor)

            ScrollView {
                VStack {
                    ForEach(model.colorHistory.sorted(by: { $0.createdAt > $1.createdAt })) { color in
                        HistoryColorView(color: color)
                            .transition(.move(edge: .top))
                    }
                    .animation(.interpolatingSpring(stiffness: 300, damping: 15), value: model.colorHistory)

                    if model.colorHistory.isEmpty {
                        Text("Colors you pick or change show up here.")
                            .foregroundStyle(Color.primary.opacity(0.7))
                            .multilineTextAlignment(.center)
                            .padding(.top, 8)
                    } else {
                        Button("clear history") {
                            withAnimation(.spring()) {
                                model.colorHistory = []
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                }
                .frame(maxWidth: .infinity)
                .scenePadding()
            }
            .safeAreaInset(edge: .trailing, alignment: .top, spacing: 0) {
                if showPanel, !isNarrow {
                    PickerPanel(placement: .side, editor: model.editor)
                        .padding([.vertical, .trailing], Self.panelMargin)
                        .transition(panelTransition(.trailing))
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if showPanel, isNarrow {
                    PickerPanel(placement: .bottom, editor: model.editor)
                        .padding([.horizontal, .bottom], Self.panelMargin)
                        .transition(panelTransition(.bottom))
                }
            }
        }
        .onGeometryChange(for: Bool.self) { $0.size.width < Self.narrowWidth } action: { isNarrow = $0 }
        .animation(.snappy(duration: 0.3), value: showPanel)
        .animation(.snappy(duration: 0.3), value: isNarrow)
        .frame(minWidth: 320, minHeight: showPanel ? 516 : 240)
        .toolbar(content: toolbarContent)
        .modifier(EditedColorWindow(editor: model.editor, style: model.colorStyle, alwaysAlpha: model.showAlpha, showsCode: !isNarrow))
        .task {
            model.updateDockIcon()
            // The window starts on its first control, where a stray arrow key would change the colour.
            NSApp.windows.first { $0.canBecomeMain }?.makeFirstResponder(nil)
        }
    }

    private func panelTransition(_ edge: Edge) -> AnyTransition {
        reduceMotion ? .opacity : .move(edge: edge).combined(with: .opacity)
    }

    @ToolbarContentBuilder
    func toolbarContent() -> some ToolbarContent {

        if isNarrow {
            // Without a title the buttons would sit next to the window controls.
            if #available(macOS 26.0, *) {
                ToolbarSpacer(.flexible)
            } else {
                ToolbarItem { Spacer() }
            }
        }

        ToolbarItem(placement: .automatic, content: {
            if isNarrow {
                // All names next to each other would push every button out of the toolbar.
                stylePicker.pickerStyle(.menu)
            } else {
                stylePicker
                    .pickerStyle(.segmented)
                    .frame(idealWidth: 200)
            }
        })

        ToolbarItem(placement: .automatic, content: {
            Button(action: model.pickFromScreen) {
                Label("Pick Color", systemImage: "eyedropper.halffull")
            }
            .help("Pick a color from the screen")
            .offset(y: model.setEffect ? 3 : 0)
            .animation(model.stiffBouncyAnimation, value: model.setEffect)
        })

        ToolbarItem(placement: .automatic, content: {
            Button {
                showPanel.toggle()
            } label: {
                Label(
                    showPanel ? "Hide Color Controls" : "Show Color Controls",
                    systemImage: isNarrow ? "rectangle.bottomthird.inset.filled" : "sidebar.right"
                )
            }
            .help(showPanel ? "Hide the color controls" : "Show the color controls")
            .keyboardShortcut("i", modifiers: [.command, .option])
        })
    }

    private var stylePicker: some View {
        Picker("Color style", selection: $model.colorStyle) {
            ForEach(ColorStyle.allCases, id: \.rawValue) { style in
                Text(style.rawValue).tag(style)
            }
        }
        .help("The format that is copied when you pick a color or click one in the history")
    }
}

/// Follows the editor by itself, so a drag does not redraw the history.
private struct EditedColor: View {
    @ObservedObject var editor: ColorEditor

    var body: some View {
        editor.color
    }
}

/// The parts of the window that follow the colour: its title, toolbar and light or dark appearance.
private struct EditedColorWindow: ViewModifier {
    @ObservedObject var editor: ColorEditor
    let style: ColorStyle
    let alwaysAlpha: Bool
    /// A narrow toolbar needs the room for its buttons.
    let showsCode: Bool

    func body(content: Content) -> some View {
        content
            .navigationSubtitle(showsCode ? editor.color.pasteboardText(style: style, withAlpha: alwaysAlpha) : "")
            .modifier(ToolbarTitle(isHidden: !showsCode))
            .toolbarBackground(editor.color.darker(by: 5), for: .windowToolbar)
            .preferredColorScheme(editor.color.windowTheme)
    }
}

private struct ToolbarTitle: ViewModifier {
    let isHidden: Bool

    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content.toolbar(removing: isHidden ? .title : nil)
        } else {
            content
        }
    }
}
