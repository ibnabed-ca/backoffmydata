import CoreImage
import CryptoKit
import Foundation
import ImageIO
import Vision

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("Poster: \(message)\n".utf8))
    exit(1)
}

// A readable campaign label with a stable suffix to distinguish similar names.
func referralCode(for name: String) -> String {
    let normalized = name.lowercased().precomposedStringWithCanonicalMapping
    let words = normalized.split { !$0.isASCII || (!$0.isLetter && !$0.isNumber) }
    let slug = words.isEmpty ? "location" : words.joined(separator: "-")
    let suffix = SHA256.hash(data: Data(normalized.utf8)).prefix(6)
        .map { String(format: "%02x", $0) }.joined()
    return "\(slug.prefix(51))-\(suffix)"
}

let name = CommandLine.arguments[1].split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
guard !name.isEmpty else { fail("Enter a location name.") }
let code = referralCode(for: name)
let link = "https://backoffmydataca.com/?referral=\(code)"
let template = URL(fileURLWithPath: CommandLine.arguments.count == 3
                   ? CommandLine.arguments[2] : "Privacy poster eye edit v2.png")
let panel: CGRect
let expectedSize: (Int, Int)
switch template.lastPathComponent {
case "No art.png":
    expectedSize = (1080, 1440)
    panel = CGRect(x: 354, y: 935, width: 373, height: 373)
case "Privacy poster redesign final.png":
    expectedSize = (1086, 1448)
    panel = CGRect(x: 663, y: 935, width: 373, height: 373)
case "Privacy poster interception.png":
    expectedSize = (1809, 1448)
    // The original sidebar starts at x = 1323 instead of x = 600.
    panel = CGRect(x: 1386, y: 935, width: 373, height: 373)
case "Privacy poster eye edit v2.png":
    expectedSize = (1086, 1448)
    panel = CGRect(x: 710, y: 768, width: 279, height: 273)
default:
    fail("Unsupported template filename: \(template.lastPathComponent).")
}
guard let source = CGImageSourceCreateWithURL(template as CFURL, nil),
      let original = CGImageSourceCreateImageAtIndex(source, 0, nil),
      original.width == expectedSize.0, original.height == expectedSize.1,
      let space = CGColorSpace(name: CGColorSpace.sRGB),
      let canvas = CGContext(data: nil, width: original.width, height: original.height,
                             bitsPerComponent: 8, bytesPerRow: 0, space: space,
                             bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
else { fail("Could not read the selected template or its dimensions do not match the supported design.") }

let bounds = CGRect(x: 0, y: 0, width: original.width, height: original.height)
canvas.interpolationQuality = .none
canvas.draw(original, in: bounds)
guard let normalizedOriginal = canvas.makeImage() else { fail("Could not read template pixels.") }
canvas.setFillColor(CGColor.white)
canvas.fill(CGRect(x: panel.minX, y: bounds.height - panel.maxY,
                   width: panel.width, height: panel.height))

let filter = CIFilter(name: "CIQRCodeGenerator")!
filter.setValue(Data(link.utf8), forKey: "inputMessage")
filter.setValue("M", forKey: "inputCorrectionLevel")
guard let qr = filter.outputImage,
      let symbol = CIContext().createCGImage(qr, from: qr.extent)
else { fail("Could not create the QR code.") }

// Reserve at least four white modules on each side and use whole pixels.
let scale = Int(panel.height) / (symbol.width + 8)
guard scale >= 4 else { fail("The QR code is too dense for this poster.") }
let side = CGFloat(symbol.width * scale)
let left = floor(panel.midX - side / 2)
let top = floor(panel.midY - side / 2)
canvas.draw(symbol, in: CGRect(x: left, y: bounds.height - top - side, width: side, height: side))

guard let poster = canvas.makeImage() else { fail("Could not render the poster.") }
let png = NSMutableData()
guard let destination = CGImageDestinationCreateWithData(png, "public.png" as CFString, 1, nil)
else { fail("Could not create the PNG encoder.") }
CGImageDestinationAddImage(destination, poster, CGImageSourceCopyPropertiesAtIndex(source, 0, nil))
guard CGImageDestinationFinalize(destination),
      let encoded = CGImageSourceCreateWithData(png, nil),
      let result = CGImageSourceCreateImageAtIndex(encoded, 0, nil)
else { fail("Could not encode the poster.") }

func verifyPlacement(_ result: CGImage) {
    guard result.width == original.width, result.height == original.height,
          result.bitsPerPixel == 32, normalizedOriginal.bitsPerPixel == 32,
          let before = normalizedOriginal.dataProvider?.data, let after = result.dataProvider?.data,
          let sourceBytes = CFDataGetBytePtr(before), let pixels = CFDataGetBytePtr(after)
    else { fail("Could not compare the PNG pixels.") }
    for y in 0..<result.height {
        let row = pixels + y * result.bytesPerRow
        let oldRow = sourceBytes + y * normalizedOriginal.bytesPerRow
        for x in 0..<result.width {
            let offset = x * 4
            if !panel.contains(CGPoint(x: x, y: y)) {
                guard memcmp(row + offset, oldRow + offset, 3) == 0
                else { fail("Artwork changed outside the placeholder at \(x), \(y).") }
            } else if x < Int(panel.minX) + 4 * scale || x >= Int(panel.maxX) - 4 * scale ||
                      y < Int(panel.minY) + 4 * scale || y >= Int(panel.maxY) - 4 * scale {
                guard row[offset] == 255, row[offset + 1] == 255, row[offset + 2] == 255
                else { fail("The QR margin is not white.") }
            }
        }
    }
}

verifyPlacement(result)
let scan = VNDetectBarcodesRequest()
scan.symbologies = [.qr]
do {
    try VNImageRequestHandler(cgImage: result, options: [:]).perform([scan])
    guard scan.results?.compactMap({ $0.payloadStringValue }) == [link]
    else { fail("The finished poster did not decode to the expected URL.") }
    let output = URL(fileURLWithPath: "output", isDirectory: true)
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    let file = output.appendingPathComponent("\(code)-\(UUID().uuidString).png")
    try (png as Data).write(to: file, options: .withoutOverwriting)
    print("Location  \(name)\nReferral  \(code)\nVerified  \(link)\nPoster    \(file.path)")
} catch {
    fail(error.localizedDescription)
}
