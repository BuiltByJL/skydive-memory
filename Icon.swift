import Cocoa

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
  for scale in 1...2 {
    let px = size * scale
    let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    ctx.cgContext.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
    let shape = NSBezierPath(
      roundedRect: NSRect(x: 96, y: 96, width: 832, height: 832), xRadius: 190, yRadius: 190)
    NSGradient(
      starting: NSColor(srgbRed: 0.04, green: 0.24, blue: 0.3, alpha: 1),
      ending: NSColor(srgbRed: 0.03, green: 0.62, blue: 0.54, alpha: 1))!.draw(in: shape, angle: 75)
    let symbol = NSImage(systemSymbolName: "brain.head.profile", accessibilityDescription: nil)!
      .withSymbolConfiguration(.init(paletteColors: [.white]))!
    symbol.draw(in: NSRect(x: 225, y: 219, width: 574, height: 586))
    NSGraphicsContext.restoreGraphicsState()
    let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
    try rep.representation(using: .png, properties: [:])!.write(
      to: folder.appendingPathComponent(name))
  }
}
