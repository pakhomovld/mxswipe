#import <Cocoa/Cocoa.h>
int main(int argc,char **argv) {
    @autoreleasepool {
        if(argc!=2)return 1;
        NSString *dir=[NSString stringWithUTF8String:argv[1]];
        for(int size=16;size<=512;size*=2)for(int scale=1;scale<=2;scale++){
            if(size==64)continue;
            int n=size*scale;
            NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:n pixelsHigh:n bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
            [NSGraphicsContext saveGraphicsState];
            NSGraphicsContext.currentContext=[NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
            NSAffineTransform *t=[NSAffineTransform transform];
            [t scaleBy:n/1024.0];[t concat];
            NSBezierPath *bg=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(64,64,896,896) xRadius:202 yRadius:202];
            NSGradient *g=[[NSGradient alloc] initWithStartingColor:[NSColor colorWithSRGBRed:.04 green:.10 blue:.24 alpha:1] endingColor:[NSColor colorWithSRGBRed:.12 green:.38 blue:.78 alpha:1]];
            [g drawInBezierPath:bg angle:65];
            [NSColor.whiteColor setFill];
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(318,198,388,628) xRadius:194 yRadius:194] fill];
            [[NSColor colorWithSRGBRed:.07 green:.19 blue:.41 alpha:1] setFill];
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(482,592,60,145) xRadius:30 yRadius:30] fill];
            [[NSColor colorWithSRGBRed:.3 green:1 blue:.88 alpha:1] setStroke];
            for(int k=-1;k<=1;k+=2){
                NSBezierPath *p=[NSBezierPath bezierPath];
                p.lineWidth=50;p.lineJoinStyle=NSLineJoinStyleRound;p.lineCapStyle=NSLineCapStyleRound;
                [p moveToPoint:NSMakePoint(512+k*252,600)];
                [p lineToPoint:NSMakePoint(512+k*338,512)];
                [p lineToPoint:NSMakePoint(512+k*252,424)];[p stroke];
            }
            [NSGraphicsContext restoreGraphicsState];
            NSString *name=[NSString stringWithFormat:@"icon_%dx%d%@.png",size,size,scale==2?@"@2x":@""];
            if(![[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:[dir stringByAppendingPathComponent:name] atomically:YES])return 1;
        }
    }
    return 0;
}
