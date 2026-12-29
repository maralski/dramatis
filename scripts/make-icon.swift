// Draws Resources/AppIcon.icns: a mask with a speech bubble's tail.
//   swift scripts/make-icon.swift Resources/AppIcon.icns
import AppKit

func draw(_ size: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let scale = NSAffineTransform(); scale.scale(by: CGFloat(size) / 1024); scale.concat()
    let red = NSColor(srgbRed: 0.70, green: 0.11, blue: 0.16, alpha: 1), dark = NSColor(srgbRed: 0.36, green: 0.04, blue: 0.10, alpha: 1)
    NSGradient(starting: red, ending: dark)!.draw(in: NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185), angle: -90)

    let mask = NSBezierPath()
    mask.move(to: NSPoint(x: 260, y: 740))
    mask.curve(to: NSPoint(x: 764, y: 740), controlPoint1: NSPoint(x: 420, y: 690), controlPoint2: NSPoint(x: 604, y: 690))
    mask.curve(to: NSPoint(x: 560, y: 300), controlPoint1: NSPoint(x: 800, y: 520), controlPoint2: NSPoint(x: 720, y: 340))
    mask.line(to: NSPoint(x: 400, y: 210))
    mask.line(to: NSPoint(x: 430, y: 310))
    mask.curve(to: NSPoint(x: 260, y: 740), controlPoint1: NSPoint(x: 290, y: 370), controlPoint2: NSPoint(x: 230, y: 540))
    mask.close()
    NSColor(srgbRed: 0.99, green: 0.95, blue: 0.87, alpha: 1).setFill()
    mask.fill()

    dark.setFill()
    for x in [345.0, 565.0] {
        let eye = NSBezierPath()
        eye.move(to: NSPoint(x: x, y: 570))
        eye.curve(to: NSPoint(x: x + 114, y: 570), controlPoint1: NSPoint(x: x + 25, y: 650), controlPoint2: NSPoint(x: x + 89, y: 650))
        eye.curve(to: NSPoint(x: x, y: 570), controlPoint1: NSPoint(x: x + 80, y: 600), controlPoint2: NSPoint(x: x + 34, y: 600))
        eye.fill()
    }
    let mouth = NSBezierPath()
    mouth.move(to: NSPoint(x: 375, y: 480))
    mouth.curve(to: NSPoint(x: 649, y: 480), controlPoint1: NSPoint(x: 450, y: 445), controlPoint2: NSPoint(x: 574, y: 445))
    mouth.curve(to: NSPoint(x: 375, y: 480), controlPoint1: NSPoint(x: 610, y: 340), controlPoint2: NSPoint(x: 414, y: 340))
    mouth.fill()
    return rep.representation(using: .png, properties: [:])!
}

let set = FileManager.default.temporaryDirectory.appending(path: "AppIcon-\(getpid()).iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    try draw(points).write(to: set.appending(path: "icon_\(points)x\(points).png"))
    try draw(points * 2).write(to: set.appending(path: "icon_\(points)x\(points)@2x.png"))
}
let convert = try Process.run(URL(fileURLWithPath: "/usr/bin/iconutil"), arguments: ["-c", "icns", set.path, "-o", CommandLine.arguments[1]])
convert.waitUntilExit()
try FileManager.default.removeItem(at: set)
exit(convert.terminationStatus)
