import AppKit
import Foundation

// Draw the same Wi-Fi glyph at each size used by the Finder and Dock.
func iconPNG(size: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                  isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let scale = CGFloat(size) / 1024
    NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)
    let tile = NSBezierPath(roundedRect: NSRect(x: 80, y: 80, width: 864, height: 864),
                            xRadius: 190, yRadius: 190)
    NSGradient(starting: NSColor(srgbRed: 0.08, green: 0.31, blue: 0.64, alpha: 1),
               ending: NSColor(srgbRed: 0.06, green: 0.61, blue: 0.72, alpha: 1))!
        .draw(in: tile, angle: 60)
    NSColor.white.setStroke()
    for radius in [145.0, 260.0, 375.0] {
        let arc = NSBezierPath()
        arc.appendArc(withCenter: NSPoint(x: 512, y: 305), radius: radius,
                      startAngle: 47, endAngle: 133)
        arc.lineCapStyle = .round
        arc.lineWidth = 55
        arc.stroke()
    }
    NSColor.white.setFill()
    NSBezierPath(ovalIn: NSRect(x: 471, y: 276, width: 82, height: 82)).fill()
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

func chunk(_ type: String, _ payload: Data) -> Data {
    var bytes = Data(type.utf8)
    var length = UInt32(payload.count + 8).bigEndian
    withUnsafeBytes(of: &length) { bytes.append(contentsOf: $0) }
    bytes.append(payload)
    return bytes
}

let representations = [("icp4", 16), ("ic11", 32), ("icp5", 32), ("ic12", 64),
                       ("ic07", 128), ("ic13", 256), ("ic08", 256), ("ic14", 512),
                       ("ic09", 512), ("ic10", 1024)]
var content = Data()
for (type, size) in representations {
    content.append(chunk(type, iconPNG(size: size)))
}
try chunk("icns", content).write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
