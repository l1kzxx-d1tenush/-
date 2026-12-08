// MCAOverlay.mm - a small translucent "AC" button. Hold it still to click at the configured CPS;
// drag it to move it elsewhere on screen. Only visible while the AutoClicker toggle is on.
#import <UIKit/UIKit.h>
#include "MCACore.h"

extern mca::ClickEngine& MCAEngine(void);

#define MCA_KEY_POS_X @"mca.autoclicker.posx"
#define MCA_KEY_POS_Y @"mca.autoclicker.posy"
static const CGFloat kButtonSize = 64.0;
static const CGFloat kDragThreshold = 14.0;

@interface MCAHoldButton : UIView
@end
@implementation MCAHoldButton {
    CGPoint _touchStart;
    BOOL _dragging;
    UILabel *_label;
}
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor colorWithWhite:0.15 alpha:0.55];
        self.layer.cornerRadius = frame.size.width * 0.5;
        self.layer.borderWidth = 1.5;
        self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.5].CGColor;
        self.clipsToBounds = YES;
        _label = [[UILabel alloc] initWithFrame:self.bounds];
        _label.text = @"AC";
        _label.font = [UIFont boldSystemFontOfSize:18];
        _label.textColor = UIColor.whiteColor;
        _label.textAlignment = NSTextAlignmentCenter;
        _label.userInteractionEnabled = NO;
        [self addSubview:_label];
    }
    return self;
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UITouch *t = touches.anyObject;
    _touchStart = [t locationInView:self.superview];
    _dragging = NO;
    MCAEngine().SetHeld(true);
    [UIView animateWithDuration:0.1 animations:^{ self.alpha = 0.95; }];
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UITouch *t = touches.anyObject;
    CGPoint p = [t locationInView:self.superview];
    CGFloat dx = p.x - _touchStart.x, dy = p.y - _touchStart.y;
    if (!_dragging && (dx * dx + dy * dy) > kDragThreshold * kDragThreshold) {
        _dragging = YES;
        MCAEngine().SetHeld(false);  // became a drag, not a hold-to-click
    }
    if (_dragging) self.center = p;
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self endTouch];
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self endTouch];
}
- (void)endTouch {
    MCAEngine().SetHeld(false);
    [UIView animateWithDuration:0.15 animations:^{ self.alpha = 0.6; }];
    if (_dragging) {
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        [d setFloat:(float)self.center.x forKey:MCA_KEY_POS_X];
        [d setFloat:(float)self.center.y forKey:MCA_KEY_POS_Y];
    }
    _dragging = NO;
}
@end

static MCAHoldButton *g_button = nil;

static UIWindow *MCAFindWindow(void) {
    UIApplication *app = UIApplication.sharedApplication;
    for (UIWindow *w in app.windows) if (w.isKeyWindow) return w;
    return app.windows.firstObject;
}

static void MCATryInstall(int attempt) {
    if (g_button) return;
    UIWindow *w = MCAFindWindow();
    if (!w) {
        if (attempt < 240)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MCATryInstall(attempt + 1); });
        return;
    }
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    float px = [d floatForKey:MCA_KEY_POS_X], py = [d floatForKey:MCA_KEY_POS_Y];
    CGPoint center = (px > 0 && py > 0) ? CGPointMake(px, py)
                                        : CGPointMake(w.bounds.size.width - 56, w.bounds.size.height * 0.55);
    g_button = [[MCAHoldButton alloc] initWithFrame:CGRectMake(0, 0, kButtonSize, kButtonSize)];
    g_button.center = center;
    g_button.alpha = 0.6;
    g_button.hidden = YES;
    g_button.autoresizingMask = UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleLeftMargin;
    [w addSubview:g_button];
    NSLog(@"[MCA] overlay installed");
}

void MCAOverlayInstall(void) { dispatch_async(dispatch_get_main_queue(), ^{ MCATryInstall(0); }); }

void MCAOverlaySetVisible(BOOL on) {
    dispatch_async(dispatch_get_main_queue(), ^{
        g_button.hidden = !on;
        if (!on) MCAEngine().SetHeld(false);
    });
}
