import AppKit

/// Draw a bubble, a single check and a warm signal dot at the target pixel size.
@main struct Icon {
    @MainActor static func main() throws {
        let dir = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        for base in [16,32,128,256,512] {
            for scale in 1...2 {
                let size = base * scale
                guard let image = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,
                    bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,
                    colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0),
                      let context = NSGraphicsContext(bitmapImageRep:image) else { throw CocoaError(.fileWriteUnknown) }
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = context
                let ctx = context.cgContext
                ctx.scaleBy(x:CGFloat(size)/1024,y:CGFloat(size)/1024)
                let plate = NSBezierPath(roundedRect:NSRect(x:100,y:100,width:824,height:824),xRadius:196,yRadius:196)
                ctx.saveGState()
                ctx.setShadow(offset:CGSize(width:0,height:-19),blur:29,color:NSColor.black.withAlphaComponent(0.23).cgColor)
                NSColor(srgbRed:0.0,green:0.30,blue:0.35,alpha:1).setFill()
                plate.fill()
                ctx.restoreGState()
                let top = NSColor(srgbRed:0.10,green:0.66,blue:0.58,alpha:1)
                let bottom = NSColor(srgbRed:0.0,green:0.29,blue:0.34,alpha:1)
                NSGradient(starting:top,ending:bottom)?.draw(in:plate,angle:-68)
                let bubble = NSBezierPath(roundedRect:NSRect(x:240,y:332,width:544,height:406),xRadius:142,yRadius:142)
                bubble.move(to:NSPoint(x:343,y:370))
                bubble.line(to:NSPoint(x:331,y:238))
                bubble.line(to:NSPoint(x:497,y:349))
                bubble.close()
                NSColor.white.setFill()
                bubble.fill()
                let tick = NSBezierPath()
                tick.move(to:NSPoint(x:386,y:534))
                tick.line(to:NSPoint(x:476,y:447))
                tick.line(to:NSPoint(x:642,y:620))
                tick.lineWidth = 66
                tick.lineCapStyle = .round
                tick.lineJoinStyle = .round
                NSColor(srgbRed:0.0,green:0.44,blue:0.42,alpha:1).setStroke()
                tick.stroke()
                NSGraphicsContext.restoreGraphicsState()
                let suffix = scale == 2 ? "@2x" : ""
                let path = dir.appending(path:"icon_\(base)x\(base)\(suffix).png")
                guard let data = image.representation(using:.png,properties:[:]) else { throw CocoaError(.fileWriteUnknown) }
                try data.write(to:path)
            }
        }
    }
}
