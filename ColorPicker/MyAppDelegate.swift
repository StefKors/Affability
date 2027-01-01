//
//  MyAppDelegate.swift
//  ColorPicker
//
//  Created by Stef Kors on 26/11/2024.
//

import SwiftUI
import AppKit

@MainActor class MyAppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, ObservableObject {
    @AppStorage("Color") private(set) var selectedColor = Color(.sRGB, red: 0.98, green: 0.9, blue: 0.2)

    @AppStorage("ColorHistory") var colorHistory: [HistoricalColor] = []
    @AppStorage("showAlpha") var showAlpha: Bool = false
    @AppStorage("ColorStyle") var colorStyle: ColorStyle = .SwiftUI {
        didSet {
            self.refreshRightClickMenu()
        }
    }
    @Published var isOn: Bool = true
    @Published var showCode: Bool = false
    @Published var setEffect: Bool = false

    /// What the window shows. Ahead of `selectedColor` only while something is being dragged.
    let editor = ColorEditor()
    /// The history entry that changes along while you try out colours.
    private var tunedEntryID: String?

    var statusItem: NSStatusItem?
    var statusBarMenu: NSMenu!

    let anchor = NSMenuItem(title: "Set Color Style", action: nil, keyEquivalent: "")

    var selectedColorLabel: String {
        selectedColor.pasteboardText(style: self.colorStyle, withAlpha: showAlpha)
    }

    let bouncyAnimation: Animation = .interpolatingSpring(stiffness: 200, damping: 15)
    let stiffBouncyAnimation: Animation = .interpolatingSpring(stiffness: 900, damping: 25)

    override init() {
        super.init()
        showSelectedColor()
    }

    private func showSelectedColor() {
        editor.value = ColorValue(selectedColor, keeping: editor.value)
    }

    /// Lets you pick any colour on the screen, and copies it.
    func pickFromScreen() {
        Task {
            guard let color = await NSColorSampler().sample() else { return }
            select(Color(nsColor: color.usingColorSpace(.sRGB) ?? color))
            tunedEntryID = nil
            colorHistory.record(selectedColor)
            setToPasteboard()
        }
    }

    /// Takes an earlier colour back into the picker. It is in the history already.
    func edit(_ color: Color) {
        select(color)
        tunedEntryID = nil
    }

    private func select(_ color: Color) {
        withAnimation(bouncyAnimation) {
            selectedColor = color
            showSelectedColor()
        }
        updateDockIcon()
    }

    /// Keeps the colour that the picker ended on. This leaves the clipboard alone: copying is one click
    /// away, and every small change would otherwise replace what you have on it.
    func finishTuning() {
        let color = editor.color
        guard color.toHex(alpha: true) != selectedColor.toHex(alpha: true) else { return }
        selectedColor = color
        tunedEntryID = colorHistory.record(color, replacing: tunedEntryID)
        updateDockIcon()
    }

    /// Keeps a colour that was typed or pasted. What you try out after it gets an entry of its own.
    func keepEnteredColor() {
        tunedEntryID = nil
        finishTuning()
        tunedEntryID = nil
    }

    /// A new view each time, because the Dock draws it once, right now, and would miss a later update.
    func updateDockIcon() {
        let size = NSApp.dockTile.size
        let view = NSHostingView(rootView: DockIcon(size: min(size.width, size.height)))
        view.frame.size = size
        NSApp.dockTile.contentView = view
        NSApp.dockTile.display()
    }

    func setToPasteboard() {
        withAnimation(bouncyAnimation) {
            setEffect = true

            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(120)) {
                self.setEffect = false
            }
        }
        copyToPasteboard()
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        showSelectedColor()
    }

    func applicationDidFinishLaunching(_ aNotification: Notification) {
        let iconView = NSHostingView(rootView: MenubarLabelView())
        iconView.frame = NSRect(x: 0, y: 0, width: 22, height: 22)
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        statusItem.button?.addSubview(iconView)
        statusItem.button?.frame = iconView.frame
        statusItem.button?.action = #selector(self.statusBarButtonClicked(_:))
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        statusBarMenu = NSMenu(title: "Status Bar Menu")
        statusBarMenu.delegate = self
        self.statusItem = statusItem
    }

    @objc func copyToPasteboard() {
        selectedColor.copyToPasteboard(style: colorStyle, alwaysAlpha: showAlpha)
    }

    @objc func selectColorStyle(_ sender: NSMenuItem) {
        if let style = ColorStyle(rawValue: sender.title) {
            print("selected \(style)")
            colorStyle = style
        }
    }

    @objc func statusBarButtonClicked(_ sender: NSStatusBarButton) {
        if let event = NSApp.currentEvent,
           event.type == NSEvent.EventType.rightMouseUp {
            rightMouseUp()
        } else {
            leftMouseUp()
        }
    }

    @objc func menuDidClose(_ menu: NSMenu) {
        statusItem?.menu = nil // remove menu so button works as before
    }

    func leftMouseUp() {
        pickFromScreen()
    }

    func refreshRightClickMenu() {
        statusItem?.menu = nil
        statusBarMenu.items = []

        let submenu = NSMenu(title: "Set Color Style")

        for style in ColorStyle.allCases {
            let item = NSMenuItem(
                title: style.rawValue,
                action: #selector(self.selectColorStyle),
                keyEquivalent: ""
            )
            item.state = style == self.colorStyle ? .on : .off
            submenu.addItem(item)
        }

        // set current item
        // if #available(macOS 14.0, *) {
        //     anchor.badge = NSMenuItemBadge(string: self.colorStyle.rawValue)
        // } else {
        //     // Fallback on earlier versions
        // }
        statusBarMenu.addItem(anchor)
        statusBarMenu.setSubmenu(submenu, for: anchor)

        statusBarMenu.addItem(.separator())

        for color in colorHistory.sorted(by: { $0.createdAt > $1.createdAt }).prefix(12) {
            statusBarMenu.addItem(colorToMenuItem(color.value))
        }
        statusItem?.menu = statusBarMenu
    }

    func rightMouseUp() {
        self.refreshRightClickMenu()
        statusItem?.button?.performClick(nil) // ...and click
    }

    func colorToMenuItem(_ color: Color) -> NSMenuItem {
        let simpleItem = NSMenuItem(
            title: color.pasteboardText(
                style: self.colorStyle,
                withAlpha: self.showAlpha
            ),
            action: #selector(
                self.copyToPasteboard
            ),
            keyEquivalent: ""
        )

        if let image = NSImage(
            systemSymbolName: "app.fill",
            accessibilityDescription: "A rectangle filled with the selected color."
        ) {
            var config = NSImage.SymbolConfiguration(textStyle: .body, scale: .large)
            config = config.applying(.init(paletteColors: [NSColor(color)]))
            simpleItem.image = image.withSymbolConfiguration(config)
        }
        return simpleItem
    }
}
