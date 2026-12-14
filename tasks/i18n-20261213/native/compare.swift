import AppKit
// Place untouched simulator frames side by side for review.
let folder = URL(fileURLWithPath:CommandLine.arguments[1])
let files = CommandLine.arguments.dropFirst(3)
let frames = files.map { NSImage(contentsOf:folder.appending(path:$0+".png"))! }
let width = 375.0
let height = width*frames[0].size.height/frames[0].size.width
let size = NSSize(width: (width+16)*Double(frames.count)+16, height:height+32)
let output = NSImage(size:size)
output.lockFocus()
NSColor(calibratedWhite:0.87,alpha:1).setFill()
NSBezierPath(rect:CGRect(origin:.zero,size:size)).fill()
for (i,frame) in frames.enumerated() {
    precondition(abs(frame.size.width/frame.size.height-width/height)<0.001)
    frame.draw(in:CGRect(x:16+Double(i)*(width+16),y:16,width:width,height:height))
}
output.unlockFocus()
let image=NSBitmapImageRep(data:output.tiffRepresentation!)!
try image.representation(using:.png,properties:[:])!.write(to:folder.appending(path:CommandLine.arguments[2]+".png"))
