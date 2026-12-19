#import <UIKit/UIKit.h>
#import <dispatch/dispatch.h>
#import <objc/runtime.h>
#import "OneShotIOS.h"

// Floating iOS control panel. Only the native UI/API flags are active here;
// game-memory access and gameplay features remain unavailable until a verified
// BrBase host bridge exists.
@interface OneShotPanelWindow : UIWindow
@end

@implementation OneShotPanelWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    // Pass touches outside the visible menu and bubble through to Black Russia.
    if (hit == self || hit == self.rootViewController.view) return nil;
    return hit;
}
@end

@interface OneShotPanelController : UIViewController
@property(nonatomic,strong) UIButton *bubble;
@property(nonatomic,strong) UIView *panel;
@property(nonatomic,assign) BOOL opened;
@property(nonatomic,assign) BOOL didPositionBubble;
@end

@implementation OneShotPanelController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;

    self.bubble = [UIButton buttonWithType:UIButtonTypeSystem];
    self.bubble.frame = CGRectMake(12, 150, 56, 56);
    self.bubble.layer.cornerRadius = 28;
    self.bubble.layer.borderWidth = 1.0;
    self.bubble.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.45].CGColor;
    self.bubble.backgroundColor = [UIColor colorWithRed:0.10 green:0.39 blue:0.92 alpha:0.97];
    [self.bubble setTitle:@"OS" forState:UIControlStateNormal];
    [self.bubble setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.bubble.titleLabel.font = [UIFont boldSystemFontOfSize:18];
    self.bubble.accessibilityLabel = @"Open OneShot menu";
    [self.bubble addTarget:self action:@selector(togglePanel) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.bubble];

    UIPanGestureRecognizer *drag =
        [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragBubble:)];
    drag.cancelsTouchesInView = NO;
    [self.bubble addGestureRecognizer:drag];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (!self.didPositionBubble && self.view.bounds.size.height > 0) {
        self.bubble.center = CGPointMake(40, self.view.bounds.size.height * 0.52);
        self.didPositionBubble = YES;
    }
    if (self.opened) [self layoutPanel];
}

- (void)layoutPanel {
    if (!self.panel) return;
    const CGFloat margin = 8.0;
    const CGFloat width = MIN(300.0, MAX(220.0, self.view.bounds.size.width - 2.0 * margin));
    const CGFloat height = 350.0;

    CGFloat x;
    if (self.bubble.center.x < self.view.bounds.size.width * 0.5) {
        x = CGRectGetMaxX(self.bubble.frame) + 10.0;
        if (x + width > self.view.bounds.size.width - margin)
            x = CGRectGetMinX(self.bubble.frame) - width - 10.0;
    } else {
        x = CGRectGetMinX(self.bubble.frame) - width - 10.0;
        if (x < margin) x = CGRectGetMaxX(self.bubble.frame) + 10.0;
    }
    x = MAX(margin, MIN(self.view.bounds.size.width - width - margin, x));
    const CGFloat maxY = MAX(margin, self.view.bounds.size.height - height - margin);
    const CGFloat y = MAX(margin, MIN(maxY, self.bubble.center.y - height * 0.5));
    self.panel.frame = CGRectMake(x, y, width, height);
}

- (UILabel *)label:(NSString *)text frame:(CGRect)frame size:(CGFloat)size color:(UIColor *)color {
    UILabel *label = [[UILabel alloc] initWithFrame:frame];
    label.text = text;
    label.textColor = color;
    label.font = [UIFont systemFontOfSize:size];
    label.numberOfLines = 1;
    return label;
}

- (void)togglePanel {
    self.opened = !self.opened;
    [self.panel removeFromSuperview];
    self.panel = nil;
    if (!self.opened) return;

    self.panel = [[UIView alloc] initWithFrame:CGRectZero];
    self.panel.backgroundColor = [UIColor colorWithWhite:0.055 alpha:0.97];
    self.panel.layer.cornerRadius = 16;
    self.panel.layer.borderWidth = 1;
    self.panel.layer.borderColor = [UIColor colorWithWhite:0.38 alpha:1].CGColor;
    self.panel.layer.shadowColor = UIColor.blackColor.CGColor;
    self.panel.layer.shadowOpacity = 0.35;
    self.panel.layer.shadowRadius = 14;
    self.panel.layer.shadowOffset = CGSizeMake(0, 5);
    [self.view addSubview:self.panel];

    CGFloat width = MIN(300.0, MAX(220.0, self.view.bounds.size.width - 16.0));
    [self.panel addSubview:[self label:@"ONESHOT  /  iOS" frame:CGRectMake(16, 12, width-58, 24)
                                  size:17 color:UIColor.whiteColor]];
    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    close.frame = CGRectMake(width-42, 8, 34, 30);
    [close setTitle:@"×" forState:UIControlStateNormal];
    [close setTitleColor:[UIColor colorWithWhite:0.85 alpha:1] forState:UIControlStateNormal];
    close.titleLabel.font = [UIFont systemFontOfSize:26 weight:UIFontWeightLight];
    [close addTarget:self action:@selector(togglePanel) forControlEvents:UIControlEventTouchUpInside];
    [self.panel addSubview:close];

    [self.panel addSubview:[self label:@"Native ARM64 overlay shell" frame:CGRectMake(16, 35, width-32, 17)
                                  size:11 color:[UIColor colorWithWhite:0.62 alpha:1]]];

    NSArray<NSDictionary *> *items = @[
        @{@"name": @"Overlay API", @"feature": @(ONESHOT_FEATURE_OVERLAY), @"enabled": @YES},
        @{@"name": @"World → Screen API", @"feature": @(ONESHOT_FEATURE_WORLD_TO_SCREEN), @"enabled": @YES},
        @{@"name": @"ESP Players", @"enabled": @NO},
        @{@"name": @"ESP Vehicles", @"enabled": @NO},
        @{@"name": @"Aim Assist", @"enabled": @NO},
        @{@"name": @"Fly / NoClip", @"enabled": @NO},
        @{@"name": @"Invulnerability", @"enabled": @NO},
        @{@"name": @"Teleport", @"enabled": @NO}
    ];

    const CGFloat rowTop = 58.0;
    const CGFloat rowHeight = 32.0;
    for (NSUInteger i = 0; i < items.count; ++i) {
        NSDictionary *item = items[i];
        CGFloat y = rowTop + i * rowHeight;
        [self.panel addSubview:[self label:item[@"name"]
                                      frame:CGRectMake(16, y, width-112, 30)
                                       size:13 color:[UIColor colorWithWhite:0.94 alpha:1]]];

        if ([item[@"enabled"] boolValue]) {
            UISwitch *toggle = [[UISwitch alloc] initWithFrame:CGRectMake(width-66, y+1, 48, 28)];
            toggle.transform = CGAffineTransformMakeScale(0.72, 0.72);
            toggle.tag = [item[@"feature"] intValue];
            toggle.on = NO;
            [toggle addTarget:self action:@selector(featureSwitchChanged:)
             forControlEvents:UIControlEventValueChanged];
            [self.panel addSubview:toggle];
        } else {
            UILabel *state = [self label:@"NOT LINKED"
                                    frame:CGRectMake(width-94, y+2, 78, 24)
                                     size:9 color:[UIColor colorWithRed:1 green:0.68 blue:0.25 alpha:1]];
            state.textAlignment = NSTextAlignmentRight;
            state.font = [UIFont monospacedSystemFontOfSize:9 weight:UIFontWeightSemibold];
            [self.panel addSubview:state];
        }

        if (i != items.count - 1) {
            UIView *separator = [[UIView alloc] initWithFrame:CGRectMake(16, y+31, width-32, 0.5)];
            separator.backgroundColor = [UIColor colorWithWhite:1 alpha:0.08];
            [self.panel addSubview:separator];
        }
    }

    UIView *divider = [[UIView alloc] initWithFrame:CGRectMake(16, 318, width-32, 0.5)];
    divider.backgroundColor = [UIColor colorWithWhite:1 alpha:0.18];
    [self.panel addSubview:divider];
    [self.panel addSubview:[self label:@"UI loaded  ·  game bridge pending"
                                  frame:CGRectMake(16, 324, width-32, 18)
                                   size:10 color:[UIColor colorWithRed:1 green:0.72 blue:0.30 alpha:1]]];

    [self layoutPanel];
}

- (void)featureSwitchChanged:(UISwitch *)sender {
    OneShotFeature feature = (OneShotFeature)sender.tag;
    if (!oneshot_ios_set_feature(feature, sender.isOn)) {
        sender.on = NO;
    }
}

- (void)dragBubble:(UIPanGestureRecognizer *)gesture {
    CGPoint delta = [gesture translationInView:self.view];
    CGPoint center = self.bubble.center;
    center.x += delta.x;
    center.y += delta.y;
    const CGFloat half = 28.0;
    center.x = MAX(half, MIN(self.view.bounds.size.width-half, center.x));
    center.y = MAX(half, MIN(self.view.bounds.size.height-half, center.y));
    self.bubble.center = center;
    [gesture setTranslation:CGPointZero inView:self.view];
    if (self.opened) [self layoutPanel];
}
@end

extern "C" __attribute__((visibility("default"))) void oneshot_ios_show_floating_menu(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIApplication *app = UIApplication.sharedApplication;
        UIWindowScene *scene = nil;
        for (UIScene *candidate in app.connectedScenes) {
            if (candidate.activationState == UISceneActivationStateForegroundActive &&
                [candidate isKindOfClass:UIWindowScene.class]) {
                scene = (UIWindowScene *)candidate;
                break;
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
