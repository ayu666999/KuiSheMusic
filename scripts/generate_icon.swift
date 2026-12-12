#!/usr/bin/env swift
import Foundation
import AppKit
import CoreGraphics

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "build/AppIcon.iconset"
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

func renderIcon(size: Int) -> NSImage {
    let s = CGFloat(size)
    let img = NSImage(size: NSSize(width: s, height: s))
    img.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        img.unlockFocus()
        return img
    }

    let inset = s * 0.08
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = rect.width * 0.225
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Clip to macOS squircle
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()

    // Deep dark studio gradient background
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        CGColor(red: 0.06, green: 0.08, blue: 0.11, alpha: 1.0),
        CGColor(red: 0.11, green: 0.14, blue: 0.19, alpha: 1.0),
        CGColor(red: 0.04, green: 0.06, blue: 0.08, alpha: 1.0)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0, 0.5, 1]) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: rect.minX, y: rect.maxY),
            end: CGPoint(x: rect.maxX, y: rect.minY),
            options: []
        )
    }

    // Subtle emerald radial glow in center
    let glowColors = [
        CGColor(red: 0.10, green: 0.90, blue: 0.65, alpha: 0.32),
        CGColor(red: 0.10, green: 0.85, blue: 0.70, alpha: 0.0)
    ] as CFArray
    let center = CGPoint(x: s * 0.5, y: s * 0.5)
    if let rGrad = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0, 1]) {
        ctx.drawRadialGradient(
            rGrad,
            startCenter: center,
            startRadius: s * 0.02,
            endCenter: center,
            endRadius: s * 0.44,
            options: []
        )
    }

    // Outer acoustic ring
    ctx.setStrokeColor(CGColor(red: 0.14, green: 0.88, blue: 0.68, alpha: 0.35))
    ctx.setLineWidth(max(1.5, s * 0.015))
    let ringR = s * 0.33
    ctx.strokeEllipse(in: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR * 2, height: ringR * 2))

    // 7 stylized ViPER EQ / waveform bars forming a sleek "V" / acoustic crest
    let heights: [CGFloat] = [0.18, 0.34, 0.52, 0.30, 0.52, 0.34, 0.18]
    let barCount = heights.count
    let barW = s * 0.052
    let gap = s * 0.026
    let totalW = CGFloat(barCount) * barW + CGFloat(barCount - 1) * gap
    let startX = (s - totalW) * 0.5

    for i in 0..<barCount {
        let bh = s * heights[i]
        let bx = startX + CGFloat(i) * (barW + gap)
        let by = center.y - bh * 0.5
        let barRect = CGRect(x: bx, y: by, width: barW, height: bh)
        let barPath = CGPath(roundedRect: barRect, cornerWidth: barW * 0.5, cornerHeight: barW * 0.5, transform: nil)

        ctx.saveGState()
        ctx.addPath(barPath)
        ctx.clip()
        let barColors = [
            CGColor(red: 0.10, green: 0.92, blue: 0.64, alpha: 1.0),
            CGColor(red: 0.18, green: 0.78, blue: 0.98, alpha: 1.0)
        ] as CFArray
        if let bGrad = CGGradient(colorsSpace: colorSpace, colors: barColors, locations: [0, 1]) {
            ctx.drawLinearGradient(
                bGrad,
                start: CGPoint(x: bx, y: by),
                end: CGPoint(x: bx, y: by + bh),
                options: []
            )
        }
        ctx.restoreGState()
    }

    ctx.restoreGState()

    // Crisp rim highlight
    ctx.addPath(path)
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.16))
    ctx.setLineWidth(max(1.0, s * 0.008))
    ctx.strokePath()

    img.unlockFocus()
    return img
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

for (name, px) in sizes {
    let img = renderIcon(size: px)
    guard let tiff = img.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        continue
    }
    let url = URL(fileURLWithPath: outDir).appendingPathComponent(name)
    try? png.write(to: url)
}
print("Generated iconset at \(outDir)")
