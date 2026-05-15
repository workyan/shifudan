import AppKit
import Foundation

struct IconSpec {
  let filename: String
  let size: Int
}

let appIconDir = URL(fileURLWithPath: "ios/Runner/Assets.xcassets/AppIcon.appiconset")
let brandingDir = URL(fileURLWithPath: "assets/branding", isDirectory: true)

let icons = [
  IconSpec(filename: "Icon-App-20x20@1x.png", size: 20),
  IconSpec(filename: "Icon-App-20x20@2x.png", size: 40),
  IconSpec(filename: "Icon-App-20x20@3x.png", size: 60),
  IconSpec(filename: "Icon-App-29x29@1x.png", size: 29),
  IconSpec(filename: "Icon-App-29x29@2x.png", size: 58),
  IconSpec(filename: "Icon-App-29x29@3x.png", size: 87),
  IconSpec(filename: "Icon-App-40x40@1x.png", size: 40),
  IconSpec(filename: "Icon-App-40x40@2x.png", size: 80),
  IconSpec(filename: "Icon-App-40x40@3x.png", size: 120),
  IconSpec(filename: "Icon-App-60x60@2x.png", size: 120),
  IconSpec(filename: "Icon-App-60x60@3x.png", size: 180),
  IconSpec(filename: "Icon-App-76x76@1x.png", size: 76),
  IconSpec(filename: "Icon-App-76x76@2x.png", size: 152),
  IconSpec(filename: "Icon-App-83.5x83.5@2x.png", size: 167),
  IconSpec(filename: "Icon-App-1024x1024@1x.png", size: 1024),
]

extension NSColor {
  convenience init(hex: Int, alpha: CGFloat = 1) {
    self.init(
      red: CGFloat((hex >> 16) & 0xff) / 255,
      green: CGFloat((hex >> 8) & 0xff) / 255,
      blue: CGFloat(hex & 0xff) / 255,
      alpha: alpha
    )
  }
}

func roundedRect(_ rect: NSRect, radius: CGFloat) -> NSBezierPath {
  NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
}

func drawIcon(size: CGFloat) -> NSImage {
  let image = NSImage(size: NSSize(width: size, height: size))
  image.lockFocus()

  NSGraphicsContext.current?.imageInterpolation = .high

  let canvas = NSRect(x: 0, y: 0, width: size, height: size)
  let background = roundedRect(canvas, radius: size * 0.225)

  let gradient = NSGradient(
    colors: [
      NSColor(hex: 0x573018),
      NSColor(hex: 0xA35322),
      NSColor(hex: 0xC86C2D),
    ],
    atLocations: [0.0, 0.56, 1.0],
    colorSpace: .deviceRGB
  )!
  gradient.draw(in: background, angle: -48)

  NSColor.white.withAlphaComponent(0.10).setFill()
  roundedRect(
    NSRect(
      x: size * 0.14,
      y: size * 0.67,
      width: size * 0.72,
      height: size * 0.18
    ),
    radius: size * 0.09
  ).fill()

  let clipRect = NSRect(
    x: size * 0.39,
    y: size * 0.76,
    width: size * 0.22,
    height: size * 0.09
  )
  NSColor(hex: 0x4A2916, alpha: 0.88).setFill()
  roundedRect(clipRect, radius: size * 0.04).fill()

  let sheetRect = NSRect(
    x: size * 0.24,
    y: size * 0.20,
    width: size * 0.52,
    height: size * 0.58
  )
  NSColor.white.setFill()
  roundedRect(sheetRect, radius: size * 0.11).fill()

  let accentRect = NSRect(
    x: sheetRect.minX,
    y: sheetRect.maxY - size * 0.10,
    width: size * 0.18,
    height: size * 0.10
  )
  NSColor(hex: 0xF0D1B6).setFill()
  roundedRect(accentRect, radius: size * 0.05).fill()

  let lineColor = NSColor(hex: 0xC86C2D, alpha: 0.88)
  let textLeft = sheetRect.minX + size * 0.08
  let textRight = sheetRect.maxX - size * 0.10
  let lineHeights = [0.63, 0.54, 0.45]
  let lineWidths = [1.0, 0.82, 0.66]

  for (index, offset) in lineHeights.enumerated() {
    let width = (textRight - textLeft) * lineWidths[index]
    let rect = NSRect(
      x: textLeft,
      y: size * offset,
      width: width,
      height: size * 0.036
    )
    lineColor.setFill()
    roundedRect(rect, radius: size * 0.018).fill()
  }

  let stampSize = size * 0.17
  let stampRect = NSRect(
    x: sheetRect.maxX - stampSize - size * 0.06,
    y: sheetRect.minY + size * 0.07,
    width: stampSize,
    height: stampSize
  )
  NSColor(hex: 0x4D7C93).setFill()
  NSBezierPath(ovalIn: stampRect).fill()

  let check = NSBezierPath()
  check.lineCapStyle = .round
  check.lineJoinStyle = .round
  check.lineWidth = size * 0.022
  check.move(to: NSPoint(x: stampRect.minX + stampSize * 0.28, y: stampRect.midY - stampSize * 0.02))
  check.line(to: NSPoint(x: stampRect.minX + stampSize * 0.45, y: stampRect.midY - stampSize * 0.18))
  check.line(to: NSPoint(x: stampRect.minX + stampSize * 0.74, y: stampRect.midY + stampSize * 0.17))
  NSColor.white.setStroke()
  check.stroke()

  image.unlockFocus()
  return image
}

func writePNG(image: NSImage, to url: URL) throws {
  guard
    let tiffData = image.tiffRepresentation,
    let bitmap = NSBitmapImageRep(data: tiffData),
    let pngData = bitmap.representation(using: .png, properties: [:])
  else {
    throw NSError(domain: "icon.export", code: 1, userInfo: nil)
  }

  try pngData.write(to: url)
}

let fileManager = FileManager.default
try fileManager.createDirectory(
  at: brandingDir,
  withIntermediateDirectories: true,
  attributes: nil
)

let master = drawIcon(size: 1024)
try writePNG(image: master, to: brandingDir.appendingPathComponent("app_icon_master_ios.png"))

for icon in icons {
  let image = drawIcon(size: CGFloat(icon.size))
  try writePNG(image: image, to: appIconDir.appendingPathComponent(icon.filename))
}

print("Generated \(icons.count) iOS app icons and assets/branding/app_icon_master_ios.png")
