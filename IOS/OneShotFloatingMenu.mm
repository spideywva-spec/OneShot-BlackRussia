#import <UIKit/UIKit.h>
#import <dispatch/dispatch.h>
#import <objc/runtime.h>
#import "OneShotIOS.h"

// Native floating OneShot panel prototype. This renders UI only; feature switches
// are intentionally not connected to BrBase memory or game hooks yet.

@interface OneShotPanelWindow : UIWindow
@end
@implementation OneShotPanelWindow
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [self hitTest:point withEvent:event];
    return hit != nil && hit != self;
}
@end

@interface OneShotPanelController : UIViewController
@property(nonatomic,strong) UIButton *bubble;
@property(nonatomic,strong) UIView *panel;
@property(nonatomic,assign) BOOL opened;
@end

@implementation OneShotPanelController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;

    self.bubble = [UIButton buttonWithType:UIButtonTypeSystem];
    self.bubble.frame = CGRectMake(12, 180, 54, 54);
    self.bubble.layer.cornerRadius = 27;
    self.bubble.backgroundColor = [UIColor colorWithRed:0.12 green:0.45 blue:0.95 alpha:0.96];
    [self.bubble setTitle:@"OS" forState:UIControlStateNormal];
    [self.bubble setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.bubble.titleLabel.font = [UIFont boldSystemFontOfSize:18];
    [self.bubble addTarget:self action:@selector(togglePanel) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.bubble];

    UIPanGestureRecognizer *drag = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragBubble:)];
    [self.bubble addGestureRecognizer:drag];
}
- (void)togglePanel {
    self.opened = !self.opened;
    [self.panel removeFromSuperview];
    self.panel = nil;
    if (!self.opened) return;

    CGFloat width = MIN(280.0, self.view.bounds.size.width - 24.0);
    self.panel = [[UIView alloc] initWithFrame:CGRectMake(76, 174, width, 310)];
    self.panel.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.96];
    self.panel.layer.cornerRadius = 16;
    self.panel.layer.borderWidth = 1;
    self.panel.layer.borderColor = [UIColor colorWithWhite:0.35 alpha:1].CGColor;
    [self.view addSubview:self.panel];

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(16, 12, width-32, 28)];
    title.text = @"ONESHOT • iOS";
    title.textColor = UIColor.whiteColor;
    title.font = [UIFont boldSystemFontOfSize:17];
    [self.panel addSubview:title];

    NSArray *items = @[@"Overlay API", @"World → Screen", @"ESP Player", @"ESP Vehicle", @"Aim Assist", @"Fly / NoClip", @"Invulnerability", @"Teleport"];
    for (NSUInteger i=0; i<items.count; ++i) {
        UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(16, 48+i*31, width-90, 30)];
        label.text = items[i];
        label.textColor = [UIColor colorWithWhite:0.92 alpha:1];
        label.font = [UIFont systemFontOfSize:14];
        [self.panel addSubview:label];
        UISwitch *toggle = [[UISwitch alloc] initWithFrame:CGRectMake(width-66, 48+i*31, 50, 30)];
        toggle.transform = CGAffineTransformMakeScale(0.78,0.78);
        toggle.on = NO;
        toggle.enabled = NO; // no game-side iOS handlers have been mapped
        [self.panel addSubview:toggle];
    }
    UILabel *status = [[UILabel alloc] initWithFrame:CGRectMake(16, 304, width-32, 18)];
    status.text = @"API flags only • game hooks not linked";
    status.textColor = [UIColor colorWithRed:1 green:0.72 blue:0.25 alpha:1];
    status.font = [UIFont systemFontOfSize:11];
    [self.panel addSubview:status];
}
- (void)featureSwitchChanged:(UISwitch *)sender {\n    OneShotFeature feature = sender.tag == 0 ? ONESHOT_FEATURE_OVERLAY : ONESHOT_FEATURE_WORLD_TO_SCREEN;\n    if (!oneshot_ios_set_feature(feature, sender.isOn)) {\n        sender.on = NO;\n    }\n}\n- (void)dragBubble:(UIPanGestureRecognizer *)gesture {
    CGPoint delta = [gesture translationInView:self.view];
    CGPoint center = self.bubble.center;
    center.x += delta.x; center.y += delta.y;
    CGFloat half = 27;
    center.x = MAX(half, MIN(self.view.bounds.size.width-half, center.x));
    center.y = MAX(half, MIN(self.view.bounds.size.height-half, center.y));
    self.bubble.center = center;
    [gesture setTranslation:CGPointZero inView:self.view];
}
@end

extern "C" __attribute__((visibility("default"))) void oneshot_ios_show_floating_menu(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIApplication *app = UIApplication.sharedApplication;
        UIWindowScene *scene = nil;
        for (UIScene *candidate in app.connectedScenes) {
            if (candidate.activationState == UISceneActivationStateForegroundActive &&
                [candidate isKindOfClass:UIWindowScene.class]) {
                scene = (UIWindowScene *)candidate; break;
            }
        }
        if (!scene) return;
        OneShotPanelWindow *window = [[OneShotPanelWindow alloc] initWithWindowScene:scene];
        window.frame = scene.coordinateSpace.bounds;
        window.windowLevel = UIWindowLevelAlert + 1;
        window.backgroundColor = UIColor.clearColor;
        window.rootViewController = [OneShotPanelController new];
        window.hidden = NO;
        objc_setAssociatedObject(app, "OneShotPanelWindow", window, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    });
}
