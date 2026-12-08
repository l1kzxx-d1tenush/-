// MCAEntry.mm - dylib entry point: loads saved settings, wires the click engine to the touch
// bridge and a CADisplayLink, then installs the menu rows and the hold-button overlay.
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#include "MCACore.h"
#include "MCATouchBridge.h"
#include "MCAUserDefaults.h"

#define MCA_KEY_ENABLED @"mca.autoclicker.enabled"
#define MCA_KEY_CPS @"mca.autoclicker.cps"

namespace mca_defaults {
int GetEnabled(void) { return [[NSUserDefaults standardUserDefaults] boolForKey:MCA_KEY_ENABLED] ? 1 : 0; }
int GetCPS(void) {
    NSInteger v = [[NSUserDefaults standardUserDefaults] integerForKey:MCA_KEY_CPS];
    return v != 0 ? mca::ClampCPS((int)v) : 8;  // 0 means "never saved yet": use the default, not clamp-to-1
}
void SetEnabled(int on) { [[NSUserDefaults standardUserDefaults] setBool:(on != 0) forKey:MCA_KEY_ENABLED]; }
void SetCPS(int cps) { [[NSUserDefaults standardUserDefaults] setInteger:cps forKey:MCA_KEY_CPS]; }
}  // namespace mca_defaults

static mca::ClickEngine g_engine;
mca::ClickEngine& MCAEngine(void) { return g_engine; }

@interface MCADriver : NSObject
@end
@implementation MCADriver {
    CADisplayLink *_link;
    void *_holdHandle;
}
- (instancetype)init {
    self = [super init];
    if (self) {
        _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
        [_link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    }
    return self;
}
- (void)tick:(CADisplayLink *)link {
    mca::Action a = g_engine.Tick(CACurrentMediaTime());
    if (a == mca::Action::Down) {
        if (!_holdHandle) _holdHandle = MCATouchBeginHold();
        MCATouchSendEdge(_holdHandle, 1);
    } else if (a == mca::Action::Up) {
        MCATouchSendEdge(_holdHandle, 0);
    }
    if (!g_engine.active() && _holdHandle) {
        MCATouchEndHold(_holdHandle);
        _holdHandle = NULL;
    }
}
@end

static MCADriver *g_driver = nil;

void MCAMenuInstall(void);
void MCAOverlayInstall(void);

__attribute__((constructor)) static void MCAStart(void) {
    @autoreleasepool {
        g_engine.SetEnabled(mca_defaults::GetEnabled() != 0);
        g_engine.SetCPS(mca_defaults::GetCPS());
        const BOOL ok = MCATouchAvailable();
        NSLog(@"[MCA] install %s (touch dispatch %s)", "ok", ok ? "available" : "UNAVAILABLE - wrong build?");
        g_driver = [[MCADriver alloc] init];
        MCAMenuInstall();
        MCAOverlayInstall();
    }
}
