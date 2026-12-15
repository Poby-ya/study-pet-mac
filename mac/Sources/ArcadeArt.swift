import AppKit

enum ArcadeArt {
    private static let images: [String:NSImage] = {
        let url = Bundle.main.url(forResource:"arcade",withExtension:"json")!
        let grids = try! JSONDecoder().decode([String:[String]].self,from:Data(contentsOf:url))
        return grids.mapValues { image($0) }
    }()
    static func image(_ grid: [String]) -> NSImage {
        let image = NSImage(size:NSSize(width:grid[0].count,height:grid.count))
        image.lockFocusFlipped(true)
        Sprites.drawSwatch(grid,left:0,top:0,scale:1)
        image.unlockFocus()
        return image
    }
    static func paint(_ key: String,_ box: NSRect) {
        if let img = images[key] { paint(img,box) }
    }
    static func paint(_ image: NSImage,_ box: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.imageInterpolation = .none
        image.draw(in:box,from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
        NSGraphicsContext.restoreGraphicsState()
    }
    static let destinations = [0,7,5,12,2,10,14,15,11]
    static let paving = [0xf5deb3,0xffc0cb,0xadd8e6,0xdeb887,0xffdab9,0xafeeee,0xd8bfd8,0x90ee90,0xb0c4de]
}
