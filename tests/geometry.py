"""Exercise the patched Objective-C routines with synthetic NSScreens. No NSApp."""
import os, subprocess, tempfile, pathlib, textwrap
root = pathlib.Path(__file__).resolve().parents[1]
driver = pathlib.Path(os.getenv("SOURCE_DIR", root / "sources/crossover-26.1.0-v2")) / "wine/dlls/winemac.drv"

def section(name, start, end):
    source = (driver / name).read_text()
    pos = source.index(start)
    return source[pos:source.index(end, pos)]

test = r'''
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <assert.h>
#include <math.h>
#include <stdbool.h>
static bool retina_on, internal = true, mirror;
static double height = 982, inset = 37;
static int count = 1;
#define CGDisplayIsBuiltin(d) (internal && (d) == 1)
#define CGDisplayIsInMirrorSet(d) mirror
@interface FakeScreen : NSObject
+ (NSArray *) screens;
@property (readonly) NSDictionary *deviceDescription;
@property (readonly) NSRect frame;
@property (readonly) NSEdgeInsets safeAreaInsets;
@end
@implementation FakeScreen
+ (NSArray *) screens {
    id s = [self new];
    return count == 1 ? @[s] : @[s,s];
}
- (NSDictionary *)deviceDescription { return @{@"NSScreenNumber": @1}; }
- (NSRect)frame { return NSMakeRect(0,0,1512,height); }
- (NSEdgeInsets)safeAreaInsets { return NSEdgeInsetsMake(inset,0,0,0); }
@end
#define NSScreen FakeScreen
'''
test += section('cocoa_display.m','static unsigned int notch_top;', 'static BOOL needs_skyrim')
test += section('macdrv_cocoa.h','static inline CGRect cgrect_mac_from_win', 'extern int macdrv_start_cocoa_app')
test += section('cocoa_display.m','static inline CGRect convert_display_rect','/*****')
test += section('cocoa_window.m','static NSScreen* screen_covered_by_rect','\n}') + '\n}\n'
test += '''
@interface Controller : NSObject
- (void)flipRect:(NSRect*)rect;
@end
@implementation Controller
'''
test += section('cocoa_app.m','    - (void) flipWineRect:', '    - (WineWindow*) frontWineWindow')
test += r'''
@end
static void verify(int expected) {
    macdrv_refresh_notch();
    assert(macdrv_notch_top() == expected);
    NSRect frame = [[NSScreen screens][0] frame];
    frame.size.height -= expected;
    assert(screen_covered_by_rect(frame, [NSScreen screens]));
    assert(!screen_covered_by_rect(NSInsetRect(frame,1,1), [NSScreen screens]));
    Controller *ctl = [Controller new];
    for (int scale = 1; scale <= 2; ++scale) {
        retina_on = scale == 2;
        CGRect monitor = cgrect_win_from_mac(convert_display_rect(frame,frame));
        assert(monitor.origin.y == 0 && monitor.size.height == (height-expected)*scale);
        NSRect rect = cgrect_mac_from_win(monitor);
        [ctl flipWineRect:&rect];
        assert(NSEqualRects(rect,frame));
        rect = NSMakeRect(70,50,640,480);
        [ctl flipWineRect:&rect];
        assert(rect.origin.y == height-expected-530);
        [ctl flipWineRect:&rect];
        assert(rect.origin.y == 50);
        for (int y = 0; y < monitor.size.height; y++) {
            CGPoint p = CGPointMake(y % (int)monitor.size.width,y);
            CGPoint q = macdrv_screen_point_to_quartz(p);
            assert(q.y == expected + y/(double)scale);
            assert(CGPointEqualToPoint(p,macdrv_screen_point_from_quartz(q)));
        }
    }
}
int main(void) {
    @autoreleasepool {
        unsetenv("WINEMAC_EXCLUDE_NOTCH"); verify(0);
        setenv("WINEMAC_EXCLUDE_NOTCH","0",1); verify(0);
        setenv("WINEMAC_EXCLUDE_NOTCH","yes",1); verify(0);
        setenv("WINEMAC_EXCLUDE_NOTCH","1",1); verify(37);
        count = 2; verify(0);
        count = 1; internal = false; verify(0);
        internal = true; mirror = true; verify(0);
        mirror = false; inset = 0; verify(0);
        inset = 28.5; height = 850; verify(29);
        inset = height; verify(0);
    }
    puts("Synthetic safe area, window frames, full screen and cursor round trips passed at 1x/2x.");
}
'''
with tempfile.TemporaryDirectory() as tmp:
    exe = tmp + '/geometry'
    subprocess.run(['clang','-x','objective-c','-fobjc-arc','-framework','Foundation',
                    '-framework','CoreGraphics','-o',exe,'-'],input=test,text=True,check=True)
    subprocess.run([exe], check=True)
