import AppKit

final class SettingsWindow: NSWindow {
    private let resize: (Int) -> Void
    private var sliders: [NSSlider] = []
    private var values: [NSTextField] = []
    private let sample = NSImageView()
    private var previewScene: PetWindow?
    private let keys = ["petSize","boardTextSize","bubbleTextSize","nameTextSize"]
    init(updater: Updater, apply: @escaping () -> Void, login: @escaping () -> Void, resize: @escaping (Int) -> Void) {
        self.resize = resize
        super.init(contentRect: NSRect(x: 0,y: 0,width: 440,height: 342),styleMask: [.titled,.closable],backing: .buffered,defer: false)
        title = "크기 조정 · 공부 친구"; isReleasedWhenClosed = false; backgroundColor = Planner.paper
        for (i, title) in ["캐릭터","칠판 글자","말풍선","닉네임"].enumerated() {
            let label = NSTextField(labelWithString: title); label.font = PixelTheme.font(12); label.frame = NSRect(x: 20,y: CGFloat(284-i*57),width: 85,height: 24); contentView?.addSubview(label)
            let initial = i == 0 ? max(50,min(150,Int(Settings.get("petSize")) ?? 100)) : DisplayPreferences.percent(keys[i])
            let slider = NSSlider(value: Double(initial), minValue: i == 0 ? 50 : 75, maxValue: i == 0 ? 150 : 200,target: self,action: #selector(changed(_:)))
            slider.tag = i; slider.frame = NSRect(x: 110,y: CGFloat(282-i*57),width: 230,height: 28); slider.isContinuous = true; contentView?.addSubview(slider); sliders.append(slider)
            let mark = NSTextField(labelWithString: "100")
            mark.font = PixelTheme.smallFont(10); mark.textColor = StatsWindow.board; mark.alignment = .center
            mark.frame = NSRect(x: i == 0 ? 212 : 148,y: CGFloat(269-i*57),width: 26,height: 14)
            contentView?.addSubview(mark)
            let value = NSTextField(labelWithString: "\(initial)%"); value.font = PixelTheme.smallFont(12); value.frame = NSRect(x: 355,y: CGFloat(284-i*57),width: 65,height: 24); contentView?.addSubview(value); values.append(value)
        }
        let reset = PixelButton(title: "기본 크기(100%)로 되돌리기", target: self, action: #selector(resetSizes))
        reset.sizeToFit(); reset.frame.origin = NSPoint(x: 20,y: 22); contentView?.addSubview(reset)
        center()
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    func showPreview(_ scene: PetWindow?) {
        previewScene = scene
        guard let content = contentView else { return }
        if scene == nil {
            if sample.superview != nil {
                sample.removeFromSuperview(); sample.image = nil
                content.subviews.forEach { $0.frame.origin.y -= 165 }
                setContentSize(NSSize(width:440,height:342))
            }
            return
        }
        if sample.superview == nil {
            setContentSize(NSSize(width:440,height:507))
            content.subviews.forEach { $0.frame.origin.y += 165 }
            sample.frame = NSRect(x:20,y:14,width:400,height:151)
            content.addSubview(sample)
        }
        updatePreview(Int(Settings.get("petSize")) ?? 100)
    }
    private func updatePreview(_ percent: Int) {
        guard let scene = previewScene else { return }
        scene.setDisplaySize(percent)
        scene.preview(.away,frame:0)
        let canvas = scene.canvasSize
        let size = scene.frame.size
        sample.image = NSImage(size:sample.bounds.size,flipped:true) { rect in
            Sprites.color(0xF6EEDF).setFill(); rect.fill()
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }
            let scale = min(rect.width/1400,rect.height/1100)
            let width = size.width*scale, height = size.height*scale
            cg.saveGState()
            cg.translateBy(x:rect.midX-width/2,y:rect.maxY-height-4)
            cg.scaleBy(x:width/canvas.width,y:height/canvas.height)
            scene.paint()
            cg.restoreGState()
            return true
        }
    }
    @objc private func resetSizes() {
        do {
            try Settings.setMany(("petSize","100"),("boardTextSize","100"),("bubbleTextSize","100"),("nameTextSize","100"))
            sliders.forEach { $0.doubleValue = 100 }
            values.forEach { $0.stringValue = "100%" }
            resize(100)
            updatePreview(100)
        } catch { NSAlert(error: error).runModal() }
    }
    @objc private func changed(_ sender: NSSlider) {
        let percent = Int((sender.doubleValue / 5).rounded()) * 5
        do {
            try Settings.set(keys[sender.tag],String(percent))
            values[sender.tag].stringValue = "\(percent)%"
            let size = Int(Settings.get("petSize")) ?? 100
            resize(size); updatePreview(size)
        }
        catch { let alert = NSAlert(); alert.messageText = "크기를 저장하지 못했어요."; alert.informativeText = error.localizedDescription; alert.runModal() }
    }
}
