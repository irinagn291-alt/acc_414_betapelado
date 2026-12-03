from pathlib import Path
import subprocess,os
p=Path(__file__).resolve().parents[1]
s=r'''
import AppKit
let out=CommandLine.arguments[1]
let art=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:1024,pixelsHigh:1024,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:4096,bitsPerPixel:32)!
NSGraphicsContext.saveGraphicsState();NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:art)!
let bg=NSBezierPath(rect:NSRect(x:0,y:0,width:1024,height:1024))
NSGradient(starting:NSColor(srgbRed:0.018,green:0.13,blue:0.072,alpha:1),ending:NSColor(srgbRed:0,green:0.62,blue:0.28,alpha:1))!.draw(in:bg,angle:45)
func box(_ r:NSRect,_ radius:CGFloat,_ color:NSColor){color.setFill();NSBezierPath(roundedRect:r,xRadius:radius,yRadius:radius).fill()}
func line(_ points:[NSPoint],_ width:CGFloat,_ color:NSColor){let p=NSBezierPath();p.move(to:points[0]);for x in points.dropFirst(){p.line(to:x)};p.lineWidth=width;p.lineCapStyle = .round;color.setStroke();p.stroke()}
let chalk=NSColor.white.withAlphaComponent(0.67)
let panel=NSRect(x:104,y:118,width:816,height:804)
box(NSRect(x:84,y:88,width:856,height:842),54,NSColor.black.withAlphaComponent(0.23))
box(panel,40,NSColor(srgbRed:0.026,green:0.26,blue:0.14,alpha:1))
let field=NSBezierPath(rect:NSRect(x:149,y:165,width:726,height:708));field.lineWidth=7;chalk.setStroke();field.stroke()
line([NSPoint(x:149,y:519),NSPoint(x:875,y:519)],7,chalk)
let center=NSBezierPath(ovalIn:NSRect(x:422,y:429,width:180,height:180));center.lineWidth=7;center.stroke()
for y in [165,754] {let r=NSBezierPath(rect:NSRect(x:366,y:y,width:292,height:119));r.lineWidth=7;r.stroke()}
let yellow=NSColor(srgbRed:1,green:0.875,blue:0,alpha:1)
func magnet(_ x:CGFloat,_ y:CGFloat,_ c:NSColor){let shadow=NSShadow();shadow.shadowColor=NSColor.black.withAlphaComponent(0.5);shadow.shadowBlurRadius=13;shadow.shadowOffset=NSSize(width:1,height:-11);NSGraphicsContext.saveGraphicsState();shadow.set();c.setFill();NSBezierPath(ovalIn:NSRect(x:x-47,y:y-47,width:94,height:94)).fill();NSGraphicsContext.restoreGraphicsState();NSColor.white.withAlphaComponent(0.33).setStroke();let r=NSBezierPath(ovalIn:NSRect(x:x-35,y:y-35,width:70,height:70));r.lineWidth=4;r.stroke()}
magnet(512,780,yellow);magnet(320,650,NSColor.white);magnet(705,650,NSColor.white);magnet(380,405,yellow);magnet(690,340,yellow)
line([NSPoint(x:406,y:450),NSPoint(x:468,y:600)],9,NSColor.white.withAlphaComponent(0.8));line([NSPoint(x:440,y:576),NSPoint(x:468,y:600),NSPoint(x:480,y:561)],9,NSColor.white.withAlphaComponent(0.8))
NSGraphicsContext.saveGraphicsState();let s=NSShadow();s.shadowColor=NSColor.black.withAlphaComponent(0.45);s.shadowBlurRadius=22;s.shadowOffset=NSSize(width:5,height:-17);s.set();NSColor.white.setFill();NSBezierPath(ovalIn:NSRect(x:705,y:80,width:240,height:240)).fill();NSGraphicsContext.restoreGraphicsState()
let pent=NSBezierPath();for i in 0..<5{let a=CGFloat(i)*2*CGFloat.pi/5+CGFloat.pi/2;let v=NSPoint(x:825+56*cos(a),y:201+56*sin(a));if i==0{pent.move(to:v)}else{pent.line(to:v)}};pent.close();NSColor(srgbRed:0.025,green:0.11,blue:0.075,alpha:1).setFill();pent.fill()
for i in 0..<5{let a=CGFloat(i)*2*CGFloat.pi/5+CGFloat.pi/2;line([NSPoint(x:825+56*cos(a),y:201+56*sin(a)),NSPoint(x:825+116*cos(a),y:201+116*sin(a))],8,NSColor(srgbRed:0.025,green:0.11,blue:0.075,alpha:1))}
NSGraphicsContext.current?.flushGraphics();NSGraphicsContext.restoreGraphicsState()
let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:1024,pixelsHigh:1024,bitsPerSample:8,samplesPerPixel:3,hasAlpha:false,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:3072,bitsPerPixel:24)!
let src=art.bitmapData!;let dst=rep.bitmapData!
for y in 0..<1024 {for x in 0..<1024 {let a=y*art.bytesPerRow+x*4;let b=y*rep.bytesPerRow+x*3;dst[b]=src[a];dst[b+1]=src[a+1];dst[b+2]=src[a+2]}}
try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:out))
'''
env=dict(os.environ,DEVELOPER_DIR='/Applications/Xcode.app/Contents/Developer',CLANG_MODULE_CACHE_PATH=str(p/'Artifacts/ModuleCache'))
subprocess.run(['swift','-',str(p/'Resources/Fieldmark.xcassets/AppIcon.appiconset/Fieldmark.png')],input=s,text=True,env=env,check=True)
