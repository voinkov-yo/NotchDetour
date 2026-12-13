import Cocoa
import ServiceManagement

// All geometry below uses Quartz coordinates (origin at top left).
func detour(_ p: CGPoint, _ cut: CGRect) -> CGPoint {
    guard p.y >= cut.minY else { return p }
    let distance = max(0, cut.minX - p.x, p.x - cut.maxX)
    let factor = min(1, max(0, (42 - distance) / 32))
    return CGPoint(x:p.x, y:max(p.y, cut.minY + (cut.height + 2) * factor))
}
func shift(_ window: CGRect, _ cut: CGRect, _ screen: CGRect) -> CGPoint? {
    guard window.minY >= screen.minY, window.minY < cut.maxY,
          window.maxX > cut.minX, window.minX < cut.maxX,
          window.height + cut.height <= screen.height else { return nil }
    return CGPoint(x:window.minX,y:cut.maxY)
}
if CommandLine.arguments.contains("--test") {
    let c = CGRect(x:646,y:0,width:179,height:32)
    for x in 646...825 { precondition(detour(CGPoint(x:x,y:1),c).y == 34) }
    for p in [CGPoint(x:500,y:1),CGPoint(x:720,y:100),CGPoint(x:710,y:-10)] { precondition(detour(p,c) == p) }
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
var previous:CGPoint?
var originalY:CGFloat?
var tap:CFMachPort?
func refresh() {
    previous=nil
    originalY=nil
    regions=NSScreen.screens.compactMap { s in
        guard let l=s.auxiliaryTopLeftArea, let r=s.auxiliaryTopRightArea,
              s.safeAreaInsets.top>0, r.minX>l.maxX,
              let id=s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {return nil}
        let b=CGDisplayBounds(id.uint32Value)
        return (b,CGRect(x:b.minX+l.maxX-s.frame.minX,y:b.minY,width:r.minX-l.maxX,height:s.safeAreaInsets.top))
    }
}
func handle(_ proxy:CGEventTapProxy,_ type:CGEventType,_ event:CGEvent,_ context:UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let tap {CGEvent.tapEnable(tap:tap,enable:true)}
        previous=nil; originalY=nil
    } else {
        let p=event.location
        if let (screen,cut)=regions.first(where:{$0.0.contains(p)}), p.y<cut.maxY+70 {
            var raw=p
            if let last=previous, let y=originalY, abs(last.x-p.x)<100, abs(last.y-p.y)<65 {
                raw.y=max(screen.minY,y+p.y-last.y)
            }
            let target=detour(raw,cut)
            originalY=target == raw ? nil : raw.y
            previous=target
            if p != target {event.location=target; CGWarpMouseCursorPosition(target)}
        } else {originalY=nil; previous=nil}
    }
    return Unmanaged.passUnretained(event)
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
    let cursor=NSButton(checkboxWithTitle:"Обходить чёлку курсором",target:nil,action:nil)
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
        if trusted && tap == nil && cursor.state == .on {
            let mask=[CGEventType.mouseMoved,.leftMouseDragged,.rightMouseDragged,.otherMouseDragged].reduce(UInt64(0)){$0 | (1 << $1.rawValue)}
            if let port=CGEvent.tapCreate(tap:.cgSessionEventTap,place:.headInsertEventTap,options:.defaultTap,eventsOfInterest:mask,callback:handle,userInfo:nil) {
                tap=port
                CFRunLoopAddSource(CFRunLoopGetMain(),CFMachPortCreateRunLoopSource(nil,port,0),.commonModes)
            }
        }
        if let port=tap, !trusted || cursor.state == .off {
            CFMachPortInvalidate(port);tap=nil;previous=nil;originalY=nil
        }
        status.stringValue = !trusted ? "Нужен доступ в «Универсальном доступе»" : regions.isEmpty ? "Экран с чёлкой не найден" : tap != nil ? "Обход курсором включён" : cursor.state == .off ? "Обход выключен" : "Перезапустите после выдачи доступа"
        if trusted && windows.state == .on && !regions.isEmpty {protectWindow()}
        UserDefaults.standard.set(cursor.state == .off,forKey:"cursorOff")
        UserDefaults.standard.set(windows.state == .on,forKey:"windows")
    }
    func applicationDidFinishLaunching(_ n:Notification){
        refresh()
        NotificationCenter.default.addObserver(forName:NSApplication.didChangeScreenParametersNotification,object:nil,queue:.main){_ in refresh()}
        cursor.state=UserDefaults.standard.bool(forKey:"cursorOff") ? .off : .on
        windows.state=UserDefaults.standard.bool(forKey:"windows") ? .on : .off
        login.state=SMAppService.mainApp.status == .enabled ? .on : .off
        login.target=self;login.action=#selector(startup)
        status.font = .boldSystemFont(ofSize:16)
        place(status,240);place(cursor,202);place(windows,170);place(login,138)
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
