import Cocoa
import ServiceManagement

// All geometry below uses Quartz coordinates (origin at top left).
func shift(_ window: CGRect, _ cut: CGRect, _ screen: CGRect) -> CGPoint? {
    guard window.minY >= screen.minY, window.minY < cut.maxY,
          window.maxX > cut.minX, window.minX < cut.maxX,
          window.height + cut.height <= screen.height else { return nil }
    return CGPoint(x:window.minX,y:cut.maxY)
}
if CommandLine.arguments.contains("--test") {
    let c = CGRect(x:646,y:0,width:179,height:32)
    let s = CGRect(x:0,y:0,width:1470,height:956)
    precondition(shift(CGRect(x:600,y:5,width:300,height:400),c,s)?.y == 32)
    precondition(shift(s,c,s) == nil)
    precondition(shift(CGRect(x:0,y:0,width:400,height:500),c,s) == nil)
    print("Geometry OK")
    exit(0)
}
func readAX(_ e:AXUIElement,_ key:String) -> CFTypeRef? {
    var value:CFTypeRef?
    guard AXUIElementCopyAttributeValue(e,key as CFString,&value) == .success else {return nil}
    return value
}
var regions:[(CGRect,CGRect)] = []
func refresh() {
    regions=NSScreen.screens.compactMap { s in
        guard let l=s.auxiliaryTopLeftArea, let r=s.auxiliaryTopRightArea,
              s.safeAreaInsets.top>0, r.minX>l.maxX,
              let id=s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {return nil}
        let b=CGDisplayBounds(id.uint32Value)
        return (b,CGRect(x:b.minX+l.maxX-s.frame.minX,y:b.minY,width:r.minX-l.maxX,height:s.safeAreaInsets.top))
    }
}
func protectWindow() {
    guard NSEvent.pressedMouseButtons == 0, let app=NSWorkspace.shared.frontmostApplication,
          app.processIdentifier != getpid() else {return}
    let element=AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(element,0.12)
    guard let w=readAX(element,"AXFocusedWindow"), CFGetTypeID(w)==AXUIElementGetTypeID() else {return}
    let window=w as! AXUIElement
    guard readAX(window,"AXSubrole") as? String == "AXStandardWindow",
          readAX(window,"AXFullScreen") as? Bool != true,
          let pos=readAX(window,"AXPosition"),let size=readAX(window,"AXSize"),
          CFGetTypeID(pos)==AXValueGetTypeID(),CFGetTypeID(size)==AXValueGetTypeID() else {return}
    var point=CGPoint.zero, dimensions=CGSize.zero
    guard AXValueGetValue(pos as! AXValue,.cgPoint,&point), AXValueGetValue(size as! AXValue,.cgSize,&dimensions) else {return}
    for (screen,cut) in regions {
        if var next=shift(CGRect(origin:point,size:dimensions),cut,screen),let value=AXValueCreate(.cgPoint,&next) {
            AXUIElementSetAttributeValue(window,"AXPosition" as CFString,value)
        }
    }
}
let app=NSApplication.shared
let settingsWindow=NSWindow(contentRect:NSRect(x:0,y:0,width:460,height:290),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
settingsWindow.title="NotchDetour"
settingsWindow.isReleasedWhenClosed=false
let status=NSTextField(labelWithString:"")
let info=NSTextField(labelWithString:"")
func place(_ v:NSView,_ y:Int) {
    v.frame=NSRect(x:22,y:y,width:416,height:28)
    settingsWindow.contentView!.addSubview(v)
}
class Controller:NSObject,NSApplicationDelegate {
    let cursor=NSButton(title:"Проба обхода на 15 секунд",target:nil,action:nil)
    let stop=NSButton(title:"Остановить",target:nil,action:nil)
    var engine=Pointer()
    var timer:Timer?
    var trialPassed=false
    @objc func halt(){
        timer?.invalidate()
        timer=nil
        engine=Pointer()
        stop.isEnabled=false
        cursor.isEnabled=true
        cursor.title=trialPassed ? "Включить обход до выхода" : "Проба обхода на 15 секунд"
    }
    @objc func begin(){
        guard timer == nil, AXIsProcessTrusted(), !regions.isEmpty else {NSSound.beep();return}
        engine.start(ProcessInfo.processInfo.systemUptime,trial:!trialPassed)
        cursor.isEnabled=false
        stop.isEnabled=true
        let tick=Timer(timeInterval:1.0/120,repeats:true){[weak self] _ in self?.move()}
        timer=tick
        RunLoop.main.add(tick,forMode:.common)
    }
    func move(){
        let now=ProcessInfo.processInfo.systemUptime
        guard !NSEvent.modifierFlags.contains(.option), !regions.isEmpty,
              let event=CGEvent(source:nil) else {halt();return}
        if now >= engine.deadline {trialPassed=true;halt();return}
        let p=event.location
        guard let (_,cut)=regions.first(where:{$0.0.contains(p)}) else {
            // Forget the previous offset on other displays.
            if let cut=regions.first?.1 {_=engine.sample(p,at:now,cut:cut,dragging:true)}
            return
        }
        let target=engine.sample(p,at:now,cut:cut,dragging:NSEvent.pressedMouseButtons != 0)
        if engine.deadline < now {halt();return}
        guard let target else {return}
        guard CGEvent(source:nil)?.location == p, NSEvent.pressedMouseButtons == 0 else {return}
        if CGWarpMouseCursorPosition(target) != .success {halt()}
    }
    let windows=NSButton(checkboxWithTitle:"Сдвигать активное окно ниже чёлки",target:nil,action:nil)
    let login=NSButton(checkboxWithTitle:"Запускать при входе",target:nil,action:nil)
    var extras:[AXUIElement]=[]
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {settingsWindow.makeKeyAndOrderFront(nil);return true}
    @objc func permission(){
        NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    @objc func startup(){
        do {
            if login.state == .on {try SMAppService.mainApp.register()} else {try SMAppService.mainApp.unregister()}
        } catch {NSAlert(error:error).runModal()}
        login.state=SMAppService.mainApp.status == .enabled ? .on : .off
    }
    @objc func press(_ item:NSMenuItem){
        if AXUIElementPerformAction(extras[item.tag],"AXPress" as CFString) != .success {NSSound.beep()}
    }
    @objc func showExtras(){
        extras=[]
        let menu=NSMenu()
        for a in NSWorkspace.shared.runningApplications where a.activationPolicy != .prohibited {
            let e=AXUIElementCreateApplication(a.processIdentifier)
            AXUIElementSetMessagingTimeout(e,0.08)
            guard let bar=readAX(e,"AXExtrasMenuBar"), CFGetTypeID(bar)==AXUIElementGetTypeID(),
                  let children=readAX(bar as! AXUIElement,"AXChildren") as? [AXUIElement] else {continue}
            for child in children {
                let name=readAX(child,"AXDescription") as? String ?? ""
                let item=menu.addItem(withTitle:(a.localizedName ?? "App")+"  "+name,action:#selector(press(_:)),keyEquivalent:"")
                item.target=self; item.tag=extras.count; extras.append(child)
            }
        }
        if extras.isEmpty {menu.addItem(withTitle:"Нет доступных значков",action:nil,keyEquivalent:"")}
        menu.popUp(positioning:nil,at:NSEvent.mouseLocation,in:nil)
    }
    func update(){
        let trusted=AXIsProcessTrusted()
        if !trusted && timer != nil {halt()}
        status.stringValue = !trusted ? "Нужен универсальный доступ" : regions.isEmpty ? "Экран с чёлкой не найден" : timer == nil ? "Обход выключен" : "Обход включён · удерживай ⌥ для остановки"
        if trusted && windows.state == .on && !regions.isEmpty {protectWindow()}
        UserDefaults.standard.set(windows.state == .on,forKey:"windows")
    }
    func applicationDidFinishLaunching(_ n:Notification){
        refresh()
        NotificationCenter.default.addObserver(forName:NSApplication.didChangeScreenParametersNotification,object:nil,queue:.main){_ in self.halt(); refresh()}
        windows.state=UserDefaults.standard.bool(forKey:"windows") ? .on : .off
        login.state=SMAppService.mainApp.status == .enabled ? .on : .off
        login.target=self;login.action=#selector(startup)
        status.font = .boldSystemFont(ofSize:16)
        cursor.target=self;cursor.action=#selector(begin)
        stop.target=self;stop.action=#selector(halt)
        halt()
        place(cursor,202)
        cursor.frame.size.width=260
        place(stop,202)
        stop.frame=NSRect(x:289,y:202,width:148,height:28)
        place(status,240);place(windows,170);place(login,138)
        place(NSButton(title:"Показать значки трея   ⌃⌥⌘ M",target:self,action:#selector(showExtras)),95)
        place(NSButton(title:"Открыть универсальный доступ",target:self,action:#selector(permission)),60)
        info.stringValue="Закрыть окно — оставить в фоне. Выход — ⌘Q."
        place(info,18)
        let menu=NSMenu(), sub=NSMenu()
        let rootItem=NSMenuItem(); menu.addItem(rootItem); rootItem.submenu=sub
        sub.addItem(withTitle:"Quit NotchDetour",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        app.mainMenu=menu
        NSEvent.addGlobalMonitorForEvents(matching:.keyDown){ e in
            if e.keyCode==46 && e.modifierFlags.intersection([.control,.option,.command,.shift]) == [.control,.option,.command] && !e.isARepeat {self.showExtras()}
        }
        update()
        Timer.scheduledTimer(withTimeInterval:0.65,repeats:true){_ in self.update()}
        settingsWindow.center();settingsWindow.makeKeyAndOrderFront(nil);app.activate(ignoringOtherApps:true)
    }
}
let controller=Controller()
app.delegate=controller
app.setActivationPolicy(.regular)
app.run()
