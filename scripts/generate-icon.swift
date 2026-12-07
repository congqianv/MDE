#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation
import ImageIO

guard CommandLine.arguments.count > 1 else {
    fputs("Usage: generate-icon.swift <output.icns>\n", stderr)
    exit(1)
}

let outputICNSPath = CommandLine.arguments[1]
let outputURL = URL(fileURLWithPath: outputICNSPath)
try? FileManager.default.createDirectory(
    at: outputURL.deletingLastPathComponent(),
    withIntermediateDirectories: true
)

func renderCGImage(pixelSize: Int, dpi: Double) -> (CGImage, Double)? {
    let s = CGFloat(pixelSize)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    cg.clear(CGRect(x: 0, y: 0, width: s, height: s))

    let inset = s * 0.085
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let corner = rect.width * 0.225
    let path = NSBezierPath(roundedRect: rect, xRadius: corner, yRadius: corner)

    // #272727 primary dark surface gradient
    let topColor = NSColor(srgbRed: 0x2F / 255.0, green: 0x2F / 255.0, blue: 0x2F / 255.0, alpha: 1.0)
    let bottomColor = NSColor(srgbRed: 0x21 / 255.0, green: 0x21 / 255.0, blue: 0x21 / 255.0, alpha: 1.0)
    let gradient = NSGradient(starting: topColor, ending: bottomColor)
    gradient?.draw(in: path, angle: -90)

    NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.12).setStroke()
    path.lineWidth = max(1.0, s * 0.012)
    path.stroke()

    let fontSize = s * 0.44
    let font = NSFont.systemFont(ofSize: fontSize, weight: .bold)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor(srgbRed: 0.95, green: 0.95, blue: 0.95, alpha: 1.0)
    ]
    let text = NSString(string: "M")
    let textSize = text.size(withAttributes: attrs)
    let textOrigin = CGPoint(
        x: (s - textSize.width) / 2.0,
        y: (s - textSize.height) / 2.0 + s * 0.03
    )
    text.draw(at: textOrigin, withAttributes: attrs)

    let barWidth = s * 0.28
    let barHeight = max(2.0, s * 0.042)
    let barRect = CGRect(
        x: (s - barWidth) / 2.0,
        y: inset + rect.height * 0.17,
        width: barWidth,
        height: barHeight
    )
    let barPath = NSBezierPath(roundedRect: barRect, xRadius: barHeight / 2, yRadius: barHeight / 2)
    NSColor(srgbRed: 0x4D / 255.0, green: 0xA3 / 255.0, blue: 1.0, alpha: 1.0).setFill()
    barPath.fill()

    NSGraphicsContext.restoreGraphicsState()
    guard let cgImg = rep.cgImage else { return nil }
    return (cgImg, dpi)
}

// Standard ICNS sizes (1x @ 72 DPI and 2x @ 144 DPI)
let entries: [(Int, Double)] = [
    (16, 72.0),
    (32, 144.0),
    (32, 72.0),
    (64, 144.0),
    (128, 72.0),
    (256, 144.0),
    (256, 72.0),
    (512, 144.0),
    (512, 72.0),
    (1024, 144.0)
]

let images = entries.compactMap { renderCGImage(pixelSize: $0.0, dpi: $0.1) }
guard let dest = CGImageDestinationCreateWithURL(
    outputURL as CFURL,
    "com.apple.icns" as CFString,
    images.count,
    nil
) else {
    fputs("Failed to create ICNS image destination\n", stderr)
    exit(1)
}

for (img, dpi) in images {
    let props: [CFString: Any] = [
        kCGImagePropertyDPIWidth: dpi,
        kCGImagePropertyDPIHeight: dpi
    ]
    CGImageDestinationAddImage(dest, img, props as CFDictionary)
}

guard CGImageDestinationFinalize(dest) else {
    fputs("Failed to finalize AppIcon.icns\n", stderr)
    exit(1)
}
