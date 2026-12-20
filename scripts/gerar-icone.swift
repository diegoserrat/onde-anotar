// Gera o ícone do app (1024 px) e todos os tamanhos do AppIcon.
// Uso: swift scripts/gerar-icone.swift
import AppKit

let base = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let pasta = base.appendingPathComponent("OndeAnotar/Resources/Assets.xcassets/AppIcon.appiconset")
try? FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)

func cor(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

let lado = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: lado, pixelsHigh: lado, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// Fundo: quadrado arredondado no grid de ícones do macOS (824 px, cantos ~185).
let fundo = NSRect(x: 100, y: 100, width: 824, height: 824)
let forma = NSBezierPath(roundedRect: fundo, xRadius: 185, yRadius: 185)
let sombra = NSShadow()
sombra.shadowColor = cor(0x0B1640, 0.35)
sombra.shadowBlurRadius = 28
sombra.shadowOffset = NSSize(width: 0, height: -12)
NSGraphicsContext.saveGraphicsState()
sombra.set()
cor(0x3A55A0).setFill()
forma.fill()
NSGraphicsContext.restoreGraphicsState()
NSGradient(starting: cor(0x4C69B8), ending: cor(0x2E4689))!.draw(in: forma, angle: -90)

// Caderno: folha branca com sombra.
let folha = NSRect(x: 262, y: 214, width: 500, height: 600)
NSGraphicsContext.saveGraphicsState()
let s2 = NSShadow(); s2.shadowColor = cor(0x0B1640, 0.35); s2.shadowBlurRadius = 30; s2.shadowOffset = NSSize(width: 0, height: -14)
s2.set()
cor(0xFFFFFF).setFill()
NSBezierPath(roundedRect: folha, xRadius: 44, yRadius: 44).fill()
NSGraphicsContext.restoreGraphicsState()

// Lombada azul-clara à esquerda.
cor(0xDCE4F7).setFill()
let lombada = NSBezierPath(roundedRect: NSRect(x: 262, y: 214, width: 96, height: 600), xRadius: 44, yRadius: 44)
lombada.fill()
NSRect(x: 314, y: 214, width: 44, height: 600).fill()

// Linhas de anotação.
cor(0x3A55A0, 0.9).setFill()
for (i, largura) in [300.0, 260, 300, 200].enumerated() {
    let y = 640 - Double(i) * 104
    NSBezierPath(roundedRect: NSRect(x: 402, y: y, width: largura, height: 30), xRadius: 15, yRadius: 15).fill()
}

// Marcador coral.
cor(0xE2583E).setFill()
let fita = NSBezierPath()
fita.move(to: NSPoint(x: 640, y: 814))
fita.line(to: NSPoint(x: 640, y: 880))
fita.line(to: NSPoint(x: 712, y: 880))
fita.line(to: NSPoint(x: 712, y: 690))
fita.line(to: NSPoint(x: 676, y: 726))
fita.line(to: NSPoint(x: 640, y: 690))
fita.close()
fita.fill()

NSGraphicsContext.restoreGraphicsState()
let mestre = pasta.appendingPathComponent("icon_1024.png")
try rep.representation(using: .png, properties: [:])!.write(to: mestre)

// Tamanhos exigidos pelo macOS.
let tamanhos: [(nome: String, px: Int, tamanho: String, escala: String)] = [
    ("icon_16x16.png", 16, "16x16", "1x"), ("icon_16x16@2x.png", 32, "16x16", "2x"),
    ("icon_32x32.png", 32, "32x32", "1x"), ("icon_32x32@2x.png", 64, "32x32", "2x"),
    ("icon_128x128.png", 128, "128x128", "1x"), ("icon_128x128@2x.png", 256, "128x128", "2x"),
    ("icon_256x256.png", 256, "256x256", "1x"), ("icon_256x256@2x.png", 512, "256x256", "2x"),
    ("icon_512x512.png", 512, "512x512", "1x"), ("icon_512x512@2x.png", 1024, "512x512", "2x"),
]
let mestreImg = NSImage(contentsOf: mestre)!
for t in tamanhos {
    let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: t.px, pixelsHigh: t.px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
    NSGraphicsContext.current?.imageInterpolation = .high
    mestreImg.draw(in: NSRect(x: 0, y: 0, width: t.px, height: t.px))
    NSGraphicsContext.restoreGraphicsState()
    try r.representation(using: .png, properties: [:])!.write(to: pasta.appendingPathComponent(t.nome))
}
try FileManager.default.removeItem(at: mestre)

let imagens = tamanhos.map { "{\"filename\":\"\($0.nome)\",\"idiom\":\"mac\",\"scale\":\"\($0.escala)\",\"size\":\"\($0.tamanho)\"}" }.joined(separator: ",\n    ")
let json = "{\n  \"images\" : [\n    \(imagens)\n  ],\n  \"info\" : { \"author\" : \"xcode\", \"version\" : 1 }\n}\n"
try json.write(to: pasta.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
print("Ícone gerado em \(pasta.path)")
