import AppKit

let destination = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("AppIcon.iconset")
try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let image = NSImage(size: NSSize(width: pixels, height: pixels))
        image.lockFocus()
        let transform = AffineTransform(scale: CGFloat(pixels) / 1024)
        (transform as NSAffineTransform).concat()
        let bounds = NSRect(x: 56, y: 56, width: 912, height: 912)
        let shape = NSBezierPath(roundedRect: bounds, xRadius: 208, yRadius: 208)
        NSGradient(starting: NSColor(white: 0.23, alpha: 1), ending: NSColor(white: 0.10, alpha: 1))!.draw(in: shape, angle: -90)
        NSColor(white: 1, alpha: 0.12).setStroke()
        shape.lineWidth = 2
        shape.stroke()
        for (index, height) in [240.0, 420, 560].enumerated() {
            let rect = NSRect(x: 250 + Double(index) * 190, y: 245, width: 140, height: height)
            NSColor(white: 1, alpha: index == 0 ? 0.5 : index == 1 ? 0.75 : 0.95).setFill()
            NSBezierPath(roundedRect: rect, xRadius: 38, yRadius: 38).fill()
        }
        image.unlockFocus()
        let bitmap = NSBitmapImageRep(data: image.tiffRepresentation!)!
        let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: destination.appendingPathComponent(name))
    }
}
