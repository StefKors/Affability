//
//  ColorPickerTests.swift
//  ColorPickerTests
//
//  Created by Stef Kors on 14/02/2023.
//

import SwiftUI
import XCTest
@testable import Affability

final class ColorPickerTests: XCTestCase {

    /// Every colour of the screenshot states must survive the trip through hex.
    func testScreenshotPalettesAreValidColors() throws {
        for state in ScreenshotState.allCases {
            XCTAssertGreaterThanOrEqual(state.palette.count, 10)
            XCTAssertEqual(Set(state.palette).count, state.palette.count)
            for hex in state.palette {
                XCTAssertEqual("#" + Color(hex: hex).toHex(), hex)
            }
        }
    }

    // MARK: - Codes

    private let orange = Color(hex: "#F2784B")
    private let seeThrough = Color(hex: "#F2784B80")

    func testCodeForEveryStyle() {
        XCTAssertEqual(ColorStyle.SwiftUI.code(for: orange).text, "Color(red: 0.94902, green: 0.470588, blue: 0.294118)")
        XCTAssertEqual(ColorStyle.NSColor.code(for: orange).text, "NSColor(red: 0.94902, green: 0.470588, blue: 0.294118, alpha: 1)")
        XCTAssertEqual(ColorStyle.UIColor.code(for: orange).text, "UIColor(red: 0.94902, green: 0.470588, blue: 0.294118, alpha: 1)")
        XCTAssertEqual(ColorStyle.Hex.code(for: orange).text, "#F2784B")
        XCTAssertEqual(ColorStyle.rgb.code(for: orange).text, "rgb(242, 120, 75)")
    }

    func testCodeIncludesOpacityWhenItMatters() {
        XCTAssertEqual(ColorStyle.SwiftUI.code(for: seeThrough).text, "Color(red: 0.94902, green: 0.470588, blue: 0.294118, opacity: 0.501961)")
        XCTAssertEqual(ColorStyle.Hex.code(for: seeThrough).text, "#F2784B80")
        XCTAssertEqual(ColorStyle.rgb.code(for: seeThrough).text, "rgba(242, 120, 75, 0.501961)")
        XCTAssertEqual(ColorStyle.Hex.code(for: orange, alwaysAlpha: true).text, "#F2784BFF")
    }

    /// A grey made from one number has no red, green and blue of its own.
    func testGreyHasAllParts() {
        XCTAssertEqual(ColorStyle.Hex.code(for: Color(nsColor: NSColor(white: 0, alpha: 1))).text, "#000000")
        XCTAssertEqual(ColorStyle.rgb.code(for: Color(nsColor: .white)).text, "rgb(255, 255, 255)")
    }

    func testReadsItsOwnCodes() throws {
        for color in [orange, seeThrough] {
            for style in ColorStyle.allCases {
                let code = style.code(for: color).text
                XCTAssertEqual(try XCTUnwrap(Color(code: code), code).toHex(alpha: true), color.toHex(alpha: true), code)
            }
        }
    }

    func testReadsTypedColors() {
        for (text, hex) in [
            ("F80", "FF8800FF"), ("#f808", "FF880088"), (" f2784b ", "F2784BFF"), ("242, 120, 75", "F2784BFF"),
            ("242 120 75", "F2784BFF"), ("rgba(242,120,75,.5)", "F2784B80"), ("rgb(100%, 0%, 50%)", "FF0080FF"),
            ("Color(.sRGB, red: 1, green: 0, blue: 0, opacity: 1)", "FF0000FF")
        ] {
            XCTAssertEqual(Color(code: text)?.toHex(alpha: true), hex, text)
        }
        for text in ["", "#", "#12345", "orange", "hsl(20, 80%, 60%)", "rgb(300, 0, 0)", "rgb(1, 2)", "Color(red: 2, green: 0, blue: 0)"] {
            XCTAssertNil(Color(code: text), text)
        }
    }

    func testCodeWithoutOpacityKeepsTheCurrentOne() {
        XCTAssertEqual(Color(code: "#F2784B", opacity: 0)?.toHex(alpha: true), "F2784B00")
        XCTAssertEqual(Color(code: "rgb(242, 120, 75)", opacity: 0)?.toHex(alpha: true), "F2784B00")
        XCTAssertEqual(Color(code: "#F2784BFF", opacity: 0)?.toHex(alpha: true), "F2784BFF")
    }

    // MARK: - Editing

    func testColorValueRoundTrip() {
        for hex in ScreenshotState.allCases.flatMap(\.palette) {
            XCTAssertEqual("#" + ColorValue(Color(hex: hex)).color.toHex(), hex)
        }
        XCTAssertEqual(ColorValue(seeThrough).color.toHex(alpha: true), "F2784B80")
    }

    func testGreyAndBlackKeepTheHandlesInPlace() {
        let blue = ColorValue(Color(hex: "#3366CC"))
        let grey = ColorValue(Color(hex: "#808080"), keeping: blue)
        XCTAssertEqual(grey.hue, blue.hue)
        XCTAssertEqual(grey.saturation, 0)
        let black = ColorValue(Color(hex: "#000000"), keeping: blue)
        XCTAssertEqual(black.hue, blue.hue)
        XCTAssertEqual(black.saturation, blue.saturation)
    }

    func testTuningLeavesOneHistoryEntry() {
        var history: [HistoricalColor] = []
        history.record(orange)
        var id: String?
        for hex in ["#111111", "#222222", "#333333"] {
            id = history.record(Color(hex: hex), replacing: id)
        }
        XCTAssertEqual(history.map { $0.value.toHex() }, ["F2784B", "333333"])
        history.record(Color(hex: "#333333"))
        XCTAssertEqual(history.count, 2)
        // A newer colour came in, so the old entry is left alone.
        history.record(orange)
        history.record(Color(hex: "#444444"), replacing: id)
        XCTAssertEqual(history.map { $0.value.toHex() }, ["F2784B", "333333", "F2784B", "444444"])
    }

    func testHistoryKeepsOpacity() throws {
        let history = [orange, seeThrough].map { HistoricalColor(id: "", createdAt: .distantPast, value: $0) }
        let saved = try XCTUnwrap([HistoricalColor](rawValue: history.rawValue))
        XCTAssertEqual(saved.map { $0.value.toHex(alpha: true) }, ["F2784BFF", "F2784B80"])
    }

    func testThemeFollowsHowBrightAColorLooks() {
        XCTAssertEqual(Color(hex: "#0000FF").windowTheme, .dark)
        XCTAssertEqual(Color(hex: "#FFFF00").windowTheme, .light)
        XCTAssertEqual(Color(hex: "#00000020").windowTheme, .light)
    }
}
