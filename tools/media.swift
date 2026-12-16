import AppKit

// Compose the launch animation from the app's own fixture renders.
let fm = FileManager.default
let out = URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("build/social")
try fm.createDirectory(at: out, withIntermediateDirectories: true)
let green = NSColor(srgbRed: 0.06, green: 0.39, blue: 0.35, alpha: 1)
let black = NSColor(srgbRed: 0.06, green: 0.16, blue: 0.19, alpha: 1)
func text(
  _ value: String, _ x: Int, _ top: Int, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor
) {
  let attr: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color,
  ]
  let s = value as NSString
  let w = s.size(withAttributes: attr).width
  precondition(w + CGFloat(x) <= 1075, "line too long " + value)
  s.draw(
    at: NSPoint(x: CGFloat(x), y: 1080 - CGFloat(top) - s.size(withAttributes: attr).height),
    withAttributes: attr)
}
var i = 0
func scene(_ id: String, _ main: String, _ sub: String, _ page: String, _ frames: Int) throws {
  let ui = NSImage(contentsOfFile: "build/dark/" + id + ".png")!
  let frame = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: 1080, pixelsHigh: 1080, bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: frame)!
  NSColor(srgbRed: 0.91, green: 0.96, blue: 0.94, alpha: 1).setFill()
  NSRect(x: 0, y: 0, width: 1080, height: 1080).fill()
  text("Skydive Brain", 64, 44, 30, .semibold, green)
  text(page, 878, 50, 23, .medium, green)
  text(main, 60, 111, 56, .bold, black)
  text(sub, 64, 199, 29, .medium, green)
  let rect = NSRect(x: 64, y: 145, width: 952, height: 637)
  NSGraphicsContext.saveGraphicsState()
  NSBezierPath(roundedRect: rect, xRadius: 22, yRadius: 22).addClip()
  ui.draw(in: rect)
  NSGraphicsContext.restoreGraphicsState()
  text("github.com/BuiltByJL/skydive-memory", 64, 982, 26, .semibold, black)
  text("macOS   /   MIT", 814, 982, 26, .medium, green)
  NSGraphicsContext.restoreGraphicsState()
  let data = frame.representation(using: .png, properties: [:])!
  let first = out.appendingPathComponent(String(format: "%04d.png", i))
  try data.write(to: first)
  i += 1
  for _ in 1..<frames {
    let dest = out.appendingPathComponent(String(format: "%04d.png", i))
    try? fm.removeItem(at: dest)
    try fm.linkItem(at: first, to: dest)
    i += 1
  }
}
try scene(
  "projects", "I know I wrote that down.", "Connect the project guides you already use.",
  "01  /  03", 25)
for (id, q, headline, sub, end, page) in [
  (
    "college", "College robotics", "Which file has my club hours?", "Search by project and task.",
    "There it is. The guide names the exact file.", "02  /  03"
  ),
  (
    "studio", "Studio client", "What goes to the client?", "Same shortcut, different project.",
    "A PDF without speaker notes. Straight from Studio.md.", "03  /  03"
  ),
] {
  for j in 1...q.count {
    try scene(id + String(format: "%02d", j), headline, sub, page, j == q.count ? 6 : 1)
  }
  try scene(id + "-result", headline, end, page, 42)
}
