import Foundation
import Vision
import PDFKit
import AppKit

struct Block: Codable {
    let text: String
    let x: Double, y: Double, w: Double, h: Double
    let confidence: Double
}

struct Page: Codable {
    let page: Int
    let blocks: [Block]
    let text: String
}

struct Result: Codable {
    let type: String
    let file: String
    let pages: [Page]
}

func ocr(_ image: CGImage) -> [Block] {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["zh-Hans", "en-US"]
    request.usesLanguageCorrection = true
    let handler = VNImageRequestHandler(cgImage: image)
    do { try handler.perform([request]) } catch { return [] }
    guard let results = request.results else { return [] }
    return results.compactMap { obs in
        guard let c = obs.topCandidates(1).first else { return nil }
        let bb = obs.boundingBox
        return Block(text: c.string,
                     x: Double(bb.origin.x),
                     y: Double(1.0 - bb.origin.y - bb.size.height),
                     w: Double(bb.size.width),
                     h: Double(bb.size.height),
                     confidence: Double(c.confidence))
    }
}

func ocrSorted(_ image: CGImage) -> [Block] {
    ocr(image).sorted { a, b in
        if abs(a.y - b.y) > 0.01 { return a.y < b.y }
        return a.x < b.x
    }
}

func textOf(_ blocks: [Block]) -> String {
    blocks.map { $0.text }.joined(separator: "\n")
}

func fail(_ msg: String) -> Never {
    FileHandle.standardError.write((msg + "\n").data(using: .utf8)!)
    exit(1)
}

let args = CommandLine.arguments
guard args.count >= 2 else { fail("usage: swift extract.swift <image-or-pdf>") }
let path = args[1]
let url = URL(fileURLWithPath: path)
guard FileManager.default.fileExists(atPath: path) else { fail("file not found: \(path)") }

let ext = url.pathExtension.lowercased()
let result: Result
switch ext {
case "pdf":
    guard let doc = PDFDocument(url: url) else { fail("cannot open pdf: \(path)") }
    var pages: [Page] = []
    for i in 0..<doc.pageCount {
        guard let page = doc.page(at: i) else { continue }
        let bounds = page.bounds(for: .mediaBox)
        let scale: CGFloat = 2
        guard let cg = CGContext(data: nil,
                                 width: Int(bounds.width * scale),
                                 height: Int(bounds.height * scale),
                                 bitsPerComponent: 8, bytesPerRow: 0,
                                 space: CGColorSpaceCreateDeviceRGB(),
                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
        cg.scaleBy(x: scale, y: scale)
        cg.setFillColor(NSColor.white.cgColor)
        cg.fill(bounds)
        page.draw(with: .mediaBox, to: cg)
        guard let image = cg.makeImage() else { continue }
        let blocks = ocrSorted(image)
        pages.append(Page(page: i, blocks: blocks, text: textOf(blocks)))
    }
    result = Result(type: "pdf", file: path, pages: pages)
default:
    guard let image = NSImage(contentsOfFile: path)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        fail("unsupported or corrupt image: \(path)")
    }
    let blocks = ocrSorted(image)
    result = Result(type: "image", file: path, pages: [Page(page: 0, blocks: blocks, text: textOf(blocks))])
}

let encoder = JSONEncoder()
encoder.outputFormatting = [.withoutEscapingSlashes]
let data = try! encoder.encode(result)
print(String(data: data, encoding: .utf8)!)
