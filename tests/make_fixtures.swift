import Foundation
import CoreGraphics
import AppKit
import PDFKit

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "tests/fixtures"
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

func cgCtx(_ w: Int, _ h: Int) -> CGContext {
    CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
              space: CGColorSpaceCreateDeviceRGB(),
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

func drawText(_ c: CGContext, _ text: String, x: CGFloat, y: CGFloat,
              size: CGFloat, font: String, color: CGColor = NSColor.black.cgColor) {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
    let f = NSFont(name: font, size: size) ?? NSFont.systemFont(ofSize: size)
    NSAttributedString(string: text, attributes: [.font: f, .foregroundColor: NSColor(cgColor: color) ?? NSColor.black])
        .draw(at: NSPoint(x: x, y: y))
    NSGraphicsContext.restoreGraphicsState()
}

func fillRect(_ c: CGContext, _ r: CGRect, _ color: CGColor) {
    c.setFillColor(color); c.fill(r)
}

func savePNG(_ c: CGContext, _ name: String) {
    let img = c.makeImage()!
    let rep = NSBitmapImageRep(cgImage: img)
    let data = rep.representation(using: .png, properties: [:])!
    try! data.write(to: URL(fileURLWithPath: "\(outDir)/\(name)"))
}

func whitePage(_ w: Int, _ h: Int) -> CGContext {
    let c = cgCtx(w, h)
    fillRect(c, CGRect(x: 0, y: 0, width: w, height: h), NSColor.white.cgColor)
    return c
}

// code-eng.png: 英文代码截图（等宽字体，保留缩进）
do {
    let c = whitePage(550, 320)
    drawText(c, "func add(a: Int, b: Int) -> Int {\n    return a + b\n}\nlet result = add(1, 2)\nprint(result)",
             x: 20, y: 20, size: 20, font: "Menlo")
    savePNG(c, "code-eng.png")
}

// text-zh.png: 中文文字图片
do {
    let c = whitePage(400, 200)
    drawText(c, "欢迎使用多模态识别\n这是一个中文测试文档\n全文共三行内容",
             x: 20, y: 40, size: 20, font: "PingFang SC")
    savePNG(c, "text-zh.png")
}

// ui-icons.png: 带图标的 UI 截图（图标=色块+文字标签）
do {
    let c = whitePage(520, 300)
    fillRect(c, CGRect(x: 20, y: 190, width: 60, height: 40), NSColor.systemBlue.cgColor)
    fillRect(c, CGRect(x: 120, y: 190, width: 60, height: 40), NSColor.systemGreen.cgColor)
    fillRect(c, CGRect(x: 220, y: 190, width: 60, height: 40), NSColor.systemOrange.cgColor)
    drawText(c, "设置", x: 20, y: 240, size: 18, font: "PingFang SC")
    drawText(c, "搜索", x: 120, y: 240, size: 18, font: "PingFang SC")
    drawText(c, "首页", x: 220, y: 240, size: 18, font: "PingFang SC")
    drawText(c, "Error: 404 Not Found", x: 20, y: 120, size: 16, font: "Menlo", color: NSColor.systemRed.cgColor)
    savePNG(c, "ui-icons.png")
}

// photo.png: 无文字的"照片"（渐变背景+太阳圆+山形三角）
do {
    let c = cgCtx(600, 400)
    let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                          colors: [NSColor.systemTeal.cgColor, NSColor.white.cgColor] as CFArray,
                          locations: [0, 1])!
    c.drawLinearGradient(grad, start: CGPoint(x: 0, y: 400), end: CGPoint(x: 0, y: 0), options: [])
    fillRect(c, CGRect(x: 420, y: 300, width: 90, height: 90), NSColor.systemYellow.cgColor)
    let tri = CGMutablePath()
    tri.move(to: CGPoint(x: 0, y: 0)); tri.addLine(to: CGPoint(x: 250, y: 200)); tri.addLine(to: CGPoint(x: 500, y: 0)); tri.closeSubpath()
    c.addPath(tri); c.setFillColor(NSColor.systemGreen.cgColor); c.fillPath()
    savePNG(c, "photo.png")
}

// blank.png: 空白图
savePNG(whitePage(300, 200), "blank.png")

// corrupt.png: 损坏文件（非图片字节）
try! Data("this is not an image at all".utf8).write(to: URL(fileURLWithPath: "\(outDir)/corrupt.png"))

// doc-text.pdf: 文本型 PDF（两页）
do {
    let page = CGRect(x: 0, y: 0, width: 600, height: 800)
    let pdf = CGContext(URL(fileURLWithPath: "\(outDir)/doc-text.pdf") as CFURL, mediaBox: nil, nil)!
    for p in 1...2 {
        pdf.beginPDFPage(nil)
        pdf.setFillColor(NSColor.white.cgColor); pdf.fill(page)
        drawText(pdf, "PDF 文本页示例 第\(p)页\n第一行内容\n第二行内容",
                 x: 40, y: 700, size: 18, font: "PingFang SC")
        pdf.endPDFPage()
    }
    pdf.closePDF()
}

// doc-scan.pdf: 扫描型 PDF（页面内嵌文字图片）
do {
    let page = CGRect(x: 0, y: 0, width: 600, height: 800)
    let pdf = CGContext(URL(fileURLWithPath: "\(outDir)/doc-scan.pdf") as CFURL, mediaBox: nil, nil)!
    pdf.beginPDFPage(nil)
    pdf.setFillColor(NSColor.white.cgColor); pdf.fill(page)
    if let img = NSImage(contentsOfFile: "\(outDir)/text-zh.png")?
        .cgImage(forProposedRect: nil, context: nil, hints: nil) {
        pdf.draw(img, in: CGRect(x: 50, y: 300, width: 500, height: 250))
    }
    pdf.endPDFPage()
    pdf.closePDF()
}

print("fixtures written to \(outDir)")