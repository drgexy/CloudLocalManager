import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments[1])
let assets = root.appendingPathComponent("Assets", isDirectory: true)
try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)

let size = NSSize(width: 1024, height: 1024)
let image = NSImage(size: size)

func roundedRect(_ rect: NSRect, radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
}

func makeGradient(colors: [NSColor]) -> NSGradient {
    NSGradient(colors: colors.map { $0.usingColorSpace(.deviceRGB)! })!
}

image.lockFocus()
NSGraphicsContext.current?.imageInterpolation = .high

let canvas = NSRect(origin: .zero, size: size)
let bgPath = roundedRect(canvas.insetBy(dx: 44, dy: 44), radius: 210)
makeGradient(colors: [
    NSColor(calibratedRed: 0.05, green: 0.48, blue: 0.95, alpha: 1),
    NSColor(calibratedRed: 0.02, green: 0.78, blue: 0.76, alpha: 1)
]).draw(in: bgPath, angle: -38)

NSColor(calibratedWhite: 1, alpha: 0.22).setStroke()
bgPath.lineWidth = 12
bgPath.stroke()

let glow = roundedRect(NSRect(x: 86, y: 570, width: 852, height: 304), radius: 150)
NSColor(calibratedWhite: 1, alpha: 0.14).setFill()
glow.fill()

let backFile = roundedRect(NSRect(x: 238, y: 205, width: 420, height: 520), radius: 54)
NSColor(calibratedWhite: 1, alpha: 0.42).setFill()
backFile.fill()
NSColor(calibratedWhite: 1, alpha: 0.22).setStroke()
backFile.lineWidth = 6
backFile.stroke()

let frontFile = roundedRect(NSRect(x: 322, y: 248, width: 420, height: 520), radius: 58)
NSColor(calibratedWhite: 1, alpha: 0.88).setFill()
frontFile.fill()
NSColor(calibratedRed: 0.04, green: 0.42, blue: 0.74, alpha: 0.18).setStroke()
frontFile.lineWidth = 7
frontFile.stroke()

let fold = NSBezierPath()
fold.move(to: NSPoint(x: 626, y: 768))
fold.line(to: NSPoint(x: 742, y: 652))
fold.line(to: NSPoint(x: 626, y: 652))
fold.close()
NSColor(calibratedRed: 0.73, green: 0.91, blue: 1, alpha: 0.9).setFill()
fold.fill()

let cloud = NSBezierPath()
cloud.appendOval(in: NSRect(x: 238, y: 484, width: 252, height: 196))
cloud.appendOval(in: NSRect(x: 396, y: 552, width: 292, height: 238))
cloud.appendOval(in: NSRect(x: 612, y: 490, width: 226, height: 178))
cloud.append(roundedRect(NSRect(x: 290, y: 430, width: 500, height: 174), radius: 86))
NSColor(calibratedWhite: 1, alpha: 0.96).setFill()
cloud.fill()
NSColor(calibratedRed: 0.02, green: 0.38, blue: 0.78, alpha: 0.18).setStroke()
cloud.lineWidth = 8
cloud.stroke()

let checkCircle = NSBezierPath(ovalIn: NSRect(x: 625, y: 228, width: 210, height: 210))
makeGradient(colors: [
    NSColor(calibratedRed: 0.00, green: 0.78, blue: 0.55, alpha: 1),
    NSColor(calibratedRed: 0.00, green: 0.55, blue: 0.93, alpha: 1)
]).draw(in: checkCircle, angle: -35)
NSColor.white.withAlphaComponent(0.94).setStroke()
let mark = NSBezierPath()
mark.lineCapStyle = .round
mark.lineJoinStyle = .round
mark.lineWidth = 34
mark.move(to: NSPoint(x: 675, y: 334))
mark.line(to: NSPoint(x: 721, y: 287))
mark.line(to: NSPoint(x: 793, y: 378))
mark.stroke()

NSColor(calibratedWhite: 0, alpha: 0.14).setFill()
roundedRect(NSRect(x: 236, y: 158, width: 558, height: 34), radius: 17).fill()

image.unlockFocus()

let output = assets.appendingPathComponent("CloudLocalManager-1024.png")
guard
    let tiff = image.tiffRepresentation,
    let bitmap = NSBitmapImageRep(data: tiff),
    let png = bitmap.representation(using: .png, properties: [:])
else {
    fatalError("Unable to render icon")
}
try png.write(to: output)
print(output.path)
