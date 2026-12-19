import AppKit

/// 크기 조정: four rows of cells, −/+ beside them, and the desk at the chosen size under them (Windows: SettingsWindow.cs).
final class SettingsWindow: NSWindow {
    private let resize: (Int) -> Void
    private var steppers: [PixelStepper] = []
    private let sample = NSImageView(), caption = PixelTheme.label("고르면 책상 화면에 바로 보여요", color: PixelTheme.quiet)
    private var previewScene: PetWindow?
    private let keys = ["petSize","boardTextSize","bubbleTextSize","nameTextSize"]
    private let width: CGFloat = 500, plain: CGFloat = 268
    private var reset: NSButton?

    init(updater: Updater, apply: @escaping () -> Void, login: @escaping () -> Void, resize: @escaping (Int) -> Void) {
        self.resize = resize
        super.init(contentRect: NSRect(x: 0, y: 0, width: width, height: plain), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "크기 조정 · 공부 친구"; isReleasedWhenClosed = false; dressPixel()
        let page = PixelPage(); contentView = page
        for (i, title) in ["캐릭터","칠판 글자","말풍선","닉네임"].enumerated() {
            let y = 18 + CGFloat(i) * 50
            let label = PixelTheme.label(title); label.setFrameOrigin(NSPoint(x: 18, y: y + 8)); page.addSubview(label)
            let initial = i == 0 ? max(50, min(150, Int(Settings.get("petSize")) ?? 100)) : DisplayPreferences.percent(keys[i])
            let stepper = PixelStepper(frame: NSRect(x: 96, y: y, width: width - 114, height: 34), i == 0 ? 50...150 : 75...200, value: initial, title: title)
            stepper.changed = { [weak self] in self?.changed(i, $0) }
            page.addSubview(stepper); steppers.append(stepper)
        }
        let reset = ClosureButton("기본 크기(100%)로 되돌리기") { [weak self] in self?.resetSizes() }
        reset.setFrameOrigin(NSPoint(x: 18, y: 220)); page.addSubview(reset); self.reset = reset
        sample.frame = NSRect(x: 0, y: 214, width: width, height: 190); caption.setFrameOrigin(NSPoint(x: ((width - caption.frame.width) / 2).rounded(), y: 410))
        center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    func showPreview(_ scene: PetWindow?) {
        previewScene = scene
        reset?.setFrameOrigin(NSPoint(x: 18, y: scene == nil ? 220 : 434))
        if scene == nil { sample.removeFromSuperview(); caption.removeFromSuperview(); sample.image = nil; setContentSize(NSSize(width: width, height: plain)); return }
        setContentSize(NSSize(width: width, height: plain + 214))
        contentView?.addSubview(sample); contentView?.addSubview(caption)
        updatePreview(Int(Settings.get("petSize")) ?? 100)
    }
    private func updatePreview(_ percent: Int) {
        guard let scene = previewScene else { return }
        scene.setDisplaySize(percent)
        scene.preview(.studying,frame:0)
        let canvas = scene.canvasSize
        let size = scene.frame.size
        sample.image = NSImage(size:sample.bounds.size,flipped:true) { rect in
            Sprites.color(0xF6EEDF).setFill(); rect.fill()
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }
            // One scale for every choice, or a larger desk would not look larger. Without a board the largest desk and bubble just fit;
            // with one the whole classroom shows at 100 %, and what grows past the top is cut off (2026-12-19).
            let scale = (scene.board() == nil ? 3.4 : 2.15)*rect.height/(NSScreen.main?.frame.height ?? 1080)
            let width = size.width*scale, height = size.height*scale
            cg.saveGState()
            cg.translateBy(x:rect.midX-width/2,y:rect.maxY-height-4)
            cg.scaleBy(x:width/canvas.width,y:height/canvas.height)
            scene.paint()
            cg.restoreGState()
            return true
        }
    }
    private func resetSizes() {
        do {
            try Settings.setMany(("petSize","100"),("boardTextSize","100"),("bubbleTextSize","100"),("nameTextSize","100"))
            steppers.forEach { $0.show(100) }
            resize(100); updatePreview(100)
        } catch { failed(error) }
    }
    private func changed(_ row: Int, _ percent: Int) {
        do {
            try Settings.set(keys[row], String(percent))
            let size = Int(Settings.get("petSize")) ?? 100
            resize(size); updatePreview(size)
        } catch { failed(error) }
    }
    private func failed(_ error: Error) {
        let alert = PixelAlert(); alert.messageText = "크기를 저장하지 못했어요."; alert.informativeText = error.localizedDescription; alert.runModal()
    }
}
