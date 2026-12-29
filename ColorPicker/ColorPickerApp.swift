//
//  ColorPickerApp.swift
//  ColorPicker
//
//  Created by Stef Kors on 14/02/2023.
//

import SwiftUI
import AppKit

@main
struct ColorPickerApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: MyAppDelegate

    #if DEBUG
    init() {
        ScreenshotState.current?.seed()
    }
    #endif

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appDelegate)
                .frame(maxWidth: 800)
                #if DEBUG
                .task { await ScreenshotState.present() }
                #endif
        }
        .windowResizability(.contentSize)
    }
}
