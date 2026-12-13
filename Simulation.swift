import Foundation
import CoreGraphics
@main struct Simulation {
    static func main() {
        let c = CGRect(x:646,y:0,width:179,height:32)
        var samples = 0
        for offset in [CGPoint.zero,CGPoint(x:-1500,y:-960)] {
            let notch=c.offsetBy(dx:offset.x,dy:offset.y)
            for direction in [-1,1] {
                for step in [1,3,7,17,30] {
                    for height in [0,1,11,25,32,55] {
                        var engine=Pointer()
                        engine.start(0,trial:false)
                        var p=CGPoint(x:offset.x + (direction == 1 ? 550 : 920),y:offset.y + CGFloat(height))
                        for i in 1...((370+step-1)/step) {
                            p.x += CGFloat(step*direction)
                            let before=p
                            if let q=engine.sample(p,at:Double(i)/120,cut:notch){
                                precondition(q.x==p.x && abs(q.y-p.y)<=34.01)
                                p=q
                            }
                            precondition(!notch.contains(p))
                            if height==55 {precondition(p==before)}
                            samples += 1
                        }
                        if abs(p.y-offset.y-CGFloat(height))>=0.51 {print(direction,step,height,p);exit(1)}
                    }
                }
            }
        }
        let inside=CGPoint(x:700,y:2)
        var e=Pointer()
        precondition(e.sample(inside,at:0,cut:c)==nil)
        e.start(0,trial:true)
        let below=e.sample(inside,at:0,cut:c)!
        for i in 1...1000 {
            precondition(e.sample(i%2==0 ? inside : below,at:Double(i)/120,cut:c)==nil)
        }
        precondition(e.sample(CGPoint(x:700,y:35),at:9,cut:c)==nil)
        precondition(e.sample(inside,at:10,cut:c,dragging:true)==nil)
        precondition(e.sample(inside,at:15,cut:c)==nil && e.deadline<0)
        e.start(20,trial:false)
        precondition(e.sample(inside,at:21,cut:c,cancel:true)==nil && e.deadline<0)
        e.start(22,trial:false)
        precondition(e.sample(inside,at:23,cut:nil)==nil && e.deadline<0)
        e.start(24,trial:false)
        for i in 0...120 {
            _=e.sample(CGPoint(x:700+i%2,y:1),at:24+Double(i)/200,cut:c)
        }
        precondition(e.deadline<0)
        print("PASS: 120 crossings, \(samples) samples, 1000 feedback frames, escape, drag, timeout, cancel, display removal, rate cutoff")
    }
}
