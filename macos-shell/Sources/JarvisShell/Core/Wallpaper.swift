import AppKit

/// Tahoe ruhidagi abstrakt oboy: chuqur ko'kdan moviy rangga oquvchi "to'lqinlar".
/// Apple rasmlari ishlatilmaydi — rasm kod bilan chiziladi.
enum TahoeWallpaper {
    enum Variant: String { case light, dark }

    static func install(_ variant: Variant) -> String? {
        let fm = FileManager.default
        guard let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return "Papka topilmadi" }
        let dir = support.appendingPathComponent("JarvisShell", isDirectory: true)
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            for screen in NSScreen.screens {
                let px = NSSize(width: screen.frame.width * screen.backingScaleFactor,
                                height: screen.frame.height * screen.backingScaleFactor)
                guard let data = render(size: px, variant: variant) else { return "Rasm chizilmadi" }
                // Har safar yangi nom — tizim keshidagi eski rasm qolib ketmasligi uchun.
                let url = dir.appendingPathComponent("tahoe-\(variant.rawValue)-\(Int(Date().timeIntervalSince1970)).png")
                try data.write(to: url)
                try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [:])
            }
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    static func render(size: NSSize, variant: Variant) -> Data? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ), let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        let cg = ctx.cgContext
        let w = size.width, h = size.height
        let dark = variant == .dark

        // Fon
        let base = NSGradient(colors: dark
            ? [rgb(0x050B24), rgb(0x0B2A63), rgb(0x0E4C8C)]
            : [rgb(0x7EC8F2), rgb(0x3D8FE0), rgb(0x1D4FB8)])!
        base.draw(in: NSRect(x: 0, y: 0, width: w, height: h), angle: -70)

        // Oquvchi to'lqinlar (har biri yumshoq gradientli egri shakl)
        let waves: [(CGFloat, CGFloat, NSColor, NSColor)] = dark ? [
            (0.62, 0.30, rgb(0x1E6FD9, 0.85), rgb(0x0A2F7A, 0.0)),
            (0.45, 0.24, rgb(0x2FB3E8, 0.70), rgb(0x123C8C, 0.0)),
            (0.30, 0.20, rgb(0x6BD6F5, 0.55), rgb(0x1A4FA8, 0.0)),
            (0.16, 0.16, rgb(0xA8E6FA, 0.35), rgb(0x2A63C2, 0.0)),
        ] : [
            (0.66, 0.30, rgb(0xFFFFFF, 0.55), rgb(0x9AD3F7, 0.0)),
            (0.50, 0.25, rgb(0xC9ECFF, 0.65), rgb(0x5AA8EC, 0.0)),
            (0.34, 0.21, rgb(0x6BC0F5, 0.70), rgb(0x2C74D6, 0.0)),
            (0.18, 0.17, rgb(0x2E7BE0, 0.75), rgb(0x1B4FB4, 0.0)),
        ]
        for (i, wave) in waves.enumerated() {
            let (level, amp, top, bottom) = wave
            let path = NSBezierPath()
            let y0 = h * level
            path.move(to: NSPoint(x: 0, y: 0))
            path.line(to: NSPoint(x: 0, y: y0))
            let phase = CGFloat(i) * 0.9
            path.curve(to: NSPoint(x: w, y: y0 + h * amp * 0.35),
                       controlPoint1: NSPoint(x: w * (0.30 + 0.05 * sin(phase)), y: y0 + h * amp),
                       controlPoint2: NSPoint(x: w * (0.62 + 0.05 * cos(phase)), y: y0 - h * amp * 0.75))
            path.line(to: NSPoint(x: w, y: 0))
            path.close()
            cg.saveGState()
            path.addClip()
            NSGradient(starting: top, ending: bottom)!.draw(in: NSRect(x: 0, y: 0, width: w, height: y0 + h * amp), angle: -90)
            cg.restoreGState()
            // Qirradagi yorug'lik chizig'i — Liquid Glass ruhida
            cg.saveGState()
            NSColor.white.withAlphaComponent(dark ? 0.10 : 0.22).setStroke()
            let edge = NSBezierPath()
            edge.move(to: NSPoint(x: 0, y: y0))
            edge.curve(to: NSPoint(x: w, y: y0 + h * amp * 0.35),
                       controlPoint1: NSPoint(x: w * (0.30 + 0.05 * sin(phase)), y: y0 + h * amp),
                       controlPoint2: NSPoint(x: w * (0.62 + 0.05 * cos(phase)), y: y0 - h * amp * 0.75))
            edge.lineWidth = max(1, h / 900)
            edge.stroke()
            cg.restoreGState()
        }

        // Yuqoridan yumshoq nur
        let glow = NSGradient(starting: NSColor.white.withAlphaComponent(dark ? 0.06 : 0.18),
                              ending: NSColor.white.withAlphaComponent(0))!
        glow.draw(fromCenter: NSPoint(x: w * 0.35, y: h * 0.95), radius: 0,
                  toCenter: NSPoint(x: w * 0.35, y: h * 0.95), radius: w * 0.6, options: [])

        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }

    private static func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}
