// Builds Zonely/Resources/AppIcon.icns from packaging/AppIcon-source.png (1024 px, fills the whole square).
// Usage, from the project folder: swift scripts/make-icon.swift
import AppKit

/// macOS icons keep an empty margin of 100 px on a 1024 px canvas.
let marginShare = 100.0 / 1024.0
let output = "Zonely/Resources/AppIcon.icns"

guard let source = NSImage(contentsOfFile: "packaging/AppIcon-source.png") else { fatalError("No source icon. Run this from the project folder.") }
let iconset = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSGraphicsContext.current?.imageInterpolation = .high
        let canvas = NSRect(x: 0, y: 0, width: pixels, height: pixels)
        source.draw(in: canvas.insetBy(dx: canvas.width * marginShare, dy: canvas.height * marginShare))
        NSGraphicsContext.current?.flushGraphics()
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: iconset.appending(path: name))
    }
}

let iconutil = try Process.run(URL(filePath: "/usr/bin/iconutil"), arguments: ["-c", "icns", iconset.path, "-o", output])
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }
print("wrote \(output)")
