#!/usr/bin/env swift
import AppKit
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate-icon.swift <output-icns-path>\n", stderr)
    exit(1)
}

let outputICNSPath = CommandLine.arguments[1]
let tempDir = URL(fileURLWithPath: NSTemporaryDirectory())
    .appendingPathComponent("TimeCopIcon-\(UUID().uuidString)", isDirectory: true)
let iconsetURL = tempDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)

try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> Data? {
    let rep = NSBitmapImageRep(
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
    )
    guard let rep, let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext
    let s = CGFloat(pixelSize)
    let space = CGColorSpaceCreateDeviceRGB()

    // Layered deep obsidian-indigo translucent squircle
    let inset = s * 0.08
    let bgRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = s * 0.22
    let bgPath = CGPath(roundedRect: bgRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    cg.saveGState()
    cg.addPath(bgPath)
    cg.clip()

    let baseColors = [
        CGColor(red: 0.14, green: 0.15, blue: 0.21, alpha: 1.0),
        CGColor(red: 0.07, green: 0.075, blue: 0.105, alpha: 1.0)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: space, colors: baseColors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            grad,
            start: CGPoint(x: s * 0.25, y: s),
            end: CGPoint(x: s * 0.75, y: 0),
            options: []
        )
    }

    // Soft internal coral light bloom
    let bloomColors = [
        CGColor(red: 0.96, green: 0.43, blue: 0.42, alpha: 0.28),
        CGColor(red: 0.96, green: 0.43, blue: 0.42, alpha: 0.0)
    ] as CFArray
    if let bloom = CGGradient(colorsSpace: space, colors: bloomColors, locations: [0.0, 1.0]) {
        cg.drawRadialGradient(
            bloom,
            startCenter: CGPoint(x: s * 0.5, y: s * 0.52),
            startRadius: 0,
            endCenter: CGPoint(x: s * 0.5, y: s * 0.52),
            endRadius: s * 0.45,
            options: []
        )
    }

    // Upper-left specular glass sheen
    let sheenColors = [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.18),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
    ] as CFArray
    if let sheen = CGGradient(colorsSpace: space, colors: sheenColors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            sheen,
            start: CGPoint(x: s * 0.2, y: s * 0.95),
            end: CGPoint(x: s * 0.6, y: s * 0.42),
            options: []
        )
    }
    cg.restoreGState()

    // Specular rim border
    cg.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.24))
    cg.setLineWidth(max(1.0, s * 0.014))
    cg.addPath(bgPath)
    cg.strokePath()

    let center = CGPoint(x: s / 2, y: s / 2)
    let ringRadius = s * 0.285
    let ringWidth = max(1.6, s * 0.052)

    // Recessed bezel track
    cg.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.14))
    cg.setLineWidth(ringWidth)
    cg.addArc(center: center, radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    cg.strokePath()

    // Luminous coral progress arc (~74% clockwise from 12 o'clock)
    let coral = CGColor(red: 0.96, green: 0.43, blue: 0.42, alpha: 1.0)
    let startAngle = CGFloat.pi / 2
    let endAngle = startAngle - CGFloat.pi * 2 * 0.74
    cg.saveGState()
    cg.setShadow(offset: .zero, blur: max(2, s * 0.045), color: CGColor(red: 0.96, green: 0.43, blue: 0.42, alpha: 0.55))
    cg.setStrokeColor(coral)
    cg.setLineWidth(ringWidth)
    cg.setLineCap(.round)
    cg.addArc(center: center, radius: ringRadius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
    cg.strokePath()
    cg.restoreGState()

    // Pearlescent Liquid Glass droplet knob at arc tip
    let knobCenter = CGPoint(
        x: center.x + ringRadius * cos(endAngle),
        y: center.y + ringRadius * sin(endAngle)
    )
    let knobRadius = s * 0.068
    let knobRect = CGRect(
        x: knobCenter.x - knobRadius,
        y: knobCenter.y - knobRadius,
        width: knobRadius * 2,
        height: knobRadius * 2
    )
    cg.setFillColor(CGColor(red: 1.0, green: 0.96, blue: 0.96, alpha: 0.92))
    cg.fillEllipse(in: knobRect)
    cg.setStrokeColor(coral)
    cg.setLineWidth(max(1.0, s * 0.018))
    cg.strokeEllipse(in: knobRect)

    // Center crisp play glyph
    let triSize = s * 0.13
    let triPath = CGMutablePath()
    triPath.move(to: CGPoint(x: center.x - triSize * 0.34, y: center.y + triSize * 0.50))
    triPath.addLine(to: CGPoint(x: center.x + triSize * 0.56, y: center.y))
    triPath.addLine(to: CGPoint(x: center.x - triSize * 0.34, y: center.y - triSize * 0.50))
    triPath.closeSubpath()
    cg.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.92))
    cg.addPath(triPath)
    cg.fillPath()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in sizes {
    guard let png = renderIcon(pixelSize: px) else {
        fputs("Failed to render \(filename)\n", stderr)
        exit(1)
    }
    try png.write(to: iconsetURL.appendingPathComponent(filename))
}

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetURL.path, "-o", outputICNSPath]
try process.run()
process.waitUntilExit()

try? FileManager.default.removeItem(at: tempDir)

if process.terminationStatus != 0 {
    fputs("iconutil failed with status \(process.terminationStatus)\n", stderr)
    exit(process.terminationStatus)
}
