/*
MIT License

Copyright (c) 2024 kekeimiku
Copyright (c) 2024 ac0d3r

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without warranty of any kind.
*/

#import "LuckySpeederView.h"
#import "SpeedController.h"
#import <math.h>

static NSArray<NSNumber *> *LSPresets(void) {
  static NSArray<NSNumber *> *values;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ values = @[ @1.5, @2, @3, @5, @10, @20 ]; });
  return values;
}

static const CGFloat kBubbleD = 30.0;
static const CGFloat kCardW = 232.0;
static const CGFloat kCardH = 164.0;
static const CGFloat kEdge = 5.0;

@interface LuckySpeederView ()
@property(nonatomic, assign) BOOL expanded;
@property(nonatomic, assign) BOOL running;
@property(nonatomic, assign) CGFloat speed;
@property(nonatomic, assign) CGPoint dragStartCenter;
@property(nonatomic, assign) CGPoint bubbleCenterBeforeExpand;
@property(nonatomic, assign) BOOL hasBubbleCenterBeforeExpand;
@property(nonatomic, assign) BOOL restoredSavedPosition;
@property(nonatomic, assign) BOOL isApplyingSavedPosition;
@property(nonatomic, strong) UIView *bubble;
@property(nonatomic, strong) UILabel *bubbleLabel;
@property(nonatomic, strong) UIVisualEffectView *card;
@property(nonatomic, strong) UILabel *titleLabel;
@property(nonatomic, strong) UILabel *statusLabel;
@property(nonatomic, strong) UIButton *collapseButton;
@property(nonatomic, strong) NSMutableArray<UIButton *> *chips;
@property(nonatomic, strong) UIButton *minusButton;
@property(nonatomic, strong) UIButton *plusButton;
@property(nonatomic, strong) UIButton *resetButton;
@property(nonatomic, strong) UIButton *playButton;
@property(nonatomic, strong) UILabel *valueLabel;
@property(nonatomic, strong) UIButton *customButton;
@property(nonatomic, strong) UIButton *gestureProtectionButton;
@property(nonatomic, strong) NSTimer *repeatTimer;
@property(nonatomic, assign) CGFloat repeatDirection;
@property(nonatomic, assign) BOOL temporarilyPausedForBackground;
@end

@implementation LuckySpeederView

- (void)dealloc {
  [self.repeatTimer invalidate];
  [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (LuckySpeederView *)initWithSize:(CGSize)size {
  self = [super initWithFrame:CGRectMake((size.width - kBubbleD) / 2.0, (size.height - kBubbleD) / 2.0, kBubbleD, kBubbleD)];
  if (!self) return nil;
  self.backgroundColor = UIColor.clearColor;
  NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
  double savedSpeed = [defaults doubleForKey:@"LuckySpeeder.savedSpeed"];
  self.speed = (savedSpeed >= 0.1 && savedSpeed <= 999.0) ? savedSpeed : 5.0;
  self.chips = [NSMutableArray array];
  [self buildBubble];
  [self buildCard];
  [self refreshUI];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(appDidEnterBackground) name:UIApplicationDidEnterBackgroundNotification object:nil];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(appWillEnterForeground) name:UIApplicationWillEnterForegroundNotification object:nil];


  return self;
}

- (UIButton *)circleButton:(NSString *)symbol diameter:(CGFloat)diameter {
  UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
  button.backgroundColor = [UIColor colorWithWhite:1 alpha:0.09];
  button.layer.cornerRadius = diameter / 2;
  UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:diameter * 0.40 weight:UIImageSymbolWeightSemibold];
  [button setImage:[UIImage systemImageNamed:symbol withConfiguration:cfg] forState:UIControlStateNormal];
  button.tintColor = UIColor.whiteColor;
  return button;
}

- (void)buildBubble {
  self.bubble = [[UIView alloc] initWithFrame:self.bounds];
  self.bubble.backgroundColor = [UIColor colorWithRed:0.07 green:0.10 blue:0.14 alpha:0.94];
  self.bubble.layer.cornerRadius = kBubbleD / 2;
  self.bubble.layer.borderWidth = 1;
  self.bubble.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.22].CGColor;
  self.bubble.layer.shadowColor = UIColor.blackColor.CGColor;
  self.bubble.layer.shadowOpacity = 0.25;
  self.bubble.layer.shadowRadius = 8;
  self.bubble.layer.shadowOffset = CGSizeMake(0, 3);

  self.bubbleLabel = [[UILabel alloc] initWithFrame:self.bubble.bounds];
  self.bubbleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  self.bubbleLabel.textAlignment = NSTextAlignmentCenter;
  self.bubbleLabel.font = [UIFont monospacedDigitSystemFontOfSize:8 weight:UIFontWeightBold];
  self.bubbleLabel.textColor = UIColor.whiteColor;
  self.bubbleLabel.adjustsFontSizeToFitWidth = YES;
  [self.bubble addSubview:self.bubbleLabel];

  UIPanGestureRecognizer *bubblePan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleBubblePan:)];
  bubblePan.cancelsTouchesInView = NO;
  [self.bubble addGestureRecognizer:bubblePan];
  UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(expand)];
  [tap requireGestureRecognizerToFail:bubblePan];
  [self.bubble addGestureRecognizer:tap];
  [self addSubview:self.bubble];
}

- (void)buildCard {
  self.card = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterialDark]];
  self.card.hidden = YES;
  self.card.layer.cornerRadius = 19;
  self.card.layer.masksToBounds = YES;
  self.card.layer.borderWidth = 1;
  self.card.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.12].CGColor;
  [self addSubview:self.card];

  UIView *host = self.card.contentView;
  self.titleLabel = [[UILabel alloc] init];
  self.titleLabel.text = @"LUCKY SPEEDER";
  self.titleLabel.font = [UIFont systemFontOfSize:9 weight:UIFontWeightBold];
  self.titleLabel.textColor = [UIColor colorWithWhite:1 alpha:0.68];
  self.titleLabel.userInteractionEnabled = NO;
  [host addSubview:self.titleLabel];

  // Attach the pan recognizer to the card itself so the entire panel can be
  // dragged, including its empty areas. A recognized drag cancels control
  // touches; ordinary taps still reach the buttons.
  UIPanGestureRecognizer *cardPan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleCardPan:)];
  cardPan.cancelsTouchesInView = YES;
  cardPan.delaysTouchesBegan = NO;
  [self.card addGestureRecognizer:cardPan];

  self.statusLabel = [[UILabel alloc] init];
  self.statusLabel.font = [UIFont systemFontOfSize:8 weight:UIFontWeightMedium];
  self.statusLabel.textAlignment = NSTextAlignmentRight;
  [host addSubview:self.statusLabel];

  self.collapseButton = [self circleButton:@"xmark" diameter:22];
  self.collapseButton.backgroundColor = [UIColor colorWithWhite:1 alpha:0.10];
  [self.collapseButton addTarget:self action:@selector(collapse) forControlEvents:UIControlEventTouchUpInside];
  [self addPressFeedbackToControl:self.collapseButton];
  [host addSubview:self.collapseButton];

  for (NSUInteger i = 0; i < LSPresets().count; i++) {
    UIButton *chip = [UIButton buttonWithType:UIButtonTypeCustom];
    chip.tag = (NSInteger)i;
    chip.layer.cornerRadius = 9;
    chip.layer.borderWidth = 1;
    chip.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:10 weight:UIFontWeightSemibold];
    [chip setTitle:[self textForSpeed:LSPresets()[i].doubleValue] forState:UIControlStateNormal];
    [chip addTarget:self action:@selector(chipTapped:) forControlEvents:UIControlEventTouchUpInside];
    [self addPressFeedbackToControl:chip];
    [self.chips addObject:chip];
    [host addSubview:chip];
  }

  self.minusButton = [self circleButton:@"minus" diameter:36];
  [self.minusButton addTarget:self action:@selector(minusTapped) forControlEvents:UIControlEventTouchUpInside];
  [self addRepeatGestureToButton:self.minusButton direction:-1];
  [self addPressFeedbackToControl:self.minusButton];
  [host addSubview:self.minusButton];

  self.plusButton = [self circleButton:@"plus" diameter:36];
  [self.plusButton addTarget:self action:@selector(plusTapped) forControlEvents:UIControlEventTouchUpInside];
  [self addRepeatGestureToButton:self.plusButton direction:1];
  [self addPressFeedbackToControl:self.plusButton];
  [host addSubview:self.plusButton];

  self.resetButton = [self circleButton:@"arrow.counterclockwise" diameter:30];
  [self.resetButton addTarget:self action:@selector(resetTapped) forControlEvents:UIControlEventTouchUpInside];
  [self addPressFeedbackToControl:self.resetButton];
  [host addSubview:self.resetButton];

  self.playButton = [self circleButton:@"play.fill" diameter:32];
  [self.playButton addTarget:self action:@selector(playTapped) forControlEvents:UIControlEventTouchUpInside];
  [self addPressFeedbackToControl:self.playButton];
  [host addSubview:self.playButton];

  self.valueLabel = [[UILabel alloc] init];
  self.valueLabel.textAlignment = NSTextAlignmentCenter;
  self.valueLabel.font = [UIFont monospacedDigitSystemFontOfSize:17 weight:UIFontWeightBold];
  self.valueLabel.textColor = UIColor.whiteColor;
  self.valueLabel.adjustsFontSizeToFitWidth = YES;
  [host addSubview:self.valueLabel];

  self.customButton = [UIButton buttonWithType:UIButtonTypeSystem];
  self.customButton.backgroundColor = [UIColor colorWithRed:0.10 green:0.62 blue:0.58 alpha:0.20];
  self.customButton.layer.cornerRadius = 8;
  self.customButton.titleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
  [self.customButton setTitle:@"⌨  输入自定义倍数" forState:UIControlStateNormal];
  [self.customButton setTitleColor:UIColor.systemTealColor forState:UIControlStateNormal];
  [self.customButton addTarget:self action:@selector(customSpeedTapped) forControlEvents:UIControlEventTouchUpInside];
  [self addPressFeedbackToControl:self.customButton];
  [host addSubview:self.customButton];

  self.gestureProtectionButton = [UIButton buttonWithType:UIButtonTypeSystem];
  self.gestureProtectionButton.titleLabel.font = [UIFont systemFontOfSize:9 weight:UIFontWeightMedium];
  [self.gestureProtectionButton setTitleColor:[UIColor colorWithWhite:1 alpha:0.72] forState:UIControlStateNormal];
  [self.gestureProtectionButton addTarget:self action:@selector(toggleGestureProtection) forControlEvents:UIControlEventTouchUpInside];
  [host addSubview:self.gestureProtectionButton];
  [self updateGestureProtectionButton];
}

- (void)layoutCard {
  CGFloat w = kCardW, pad = 10;
  self.titleLabel.frame = CGRectMake(pad, 7, 116, 15);
  self.statusLabel.frame = CGRectMake(w - 82, 7, 43, 15);
  self.collapseButton.frame = CGRectMake(w - pad - 20, 5, 20, 20);

  CGFloat gap = 4, chipW = (w - pad * 2 - gap * 5) / 6.0;
  for (NSUInteger i = 0; i < self.chips.count; i++) {
    self.chips[i].frame = CGRectMake(pad + i * (chipW + gap), 27, chipW, 22);
  }

  self.minusButton.frame = CGRectMake(pad, 53, 36, 36);
  self.plusButton.frame = CGRectMake(pad + 40, 53, 36, 36);
  self.resetButton.frame = CGRectMake(pad + 80, 56, 30, 30);
  self.playButton.frame = CGRectMake(w - pad - 32, 54, 32, 32);
  self.valueLabel.frame = CGRectMake(124, 53, w - 124 - 49, 34);
  self.customButton.frame = CGRectMake(pad, 94, w - pad * 2, 27);
  self.gestureProtectionButton.frame = CGRectMake(pad, 124, w - pad * 2, 22);
}

- (void)addPressFeedbackToControl:(UIControl *)control {
  [control addTarget:self action:@selector(controlTouchDown:) forControlEvents:UIControlEventTouchDown];
  [control addTarget:self action:@selector(controlTouchUp:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
}

- (void)controlTouchDown:(UIControl *)control {
  [UIView animateWithDuration:0.08 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction animations:^{
    control.transform = CGAffineTransformMakeScale(0.94, 0.94);
  } completion:nil];
}

- (void)controlTouchUp:(UIControl *)control {
  [UIView animateWithDuration:0.16 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction animations:^{
    control.transform = CGAffineTransformIdentity;
  } completion:nil];
}

- (void)didMoveToSuperview {
  [super didMoveToSuperview];
  if (!self.superview || self.restoredSavedPosition) return;
  self.restoredSavedPosition = YES;
  NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
  if ([defaults objectForKey:@"LuckySpeeder.positionX"] && [defaults objectForKey:@"LuckySpeeder.positionY"]) {
    CGFloat x = [defaults doubleForKey:@"LuckySpeeder.positionX"];
    CGFloat y = [defaults doubleForKey:@"LuckySpeeder.positionY"];
    self.isApplyingSavedPosition = YES;
    self.center = CGPointMake(x * self.superview.bounds.size.width, y * self.superview.bounds.size.height);
    [self clampToVisibleArea];
    self.isApplyingSavedPosition = NO;
    [self snapBubbleToNearestEdge];
  } else {
    CGFloat y = self.superview.bounds.size.height * 0.30;
    self.center = CGPointMake(self.superview.bounds.size.width - kBubbleD / 2.0 - kEdge, y);
    [self clampToVisibleArea];
    [self snapBubbleToNearestEdge];
  }
}

- (void)savePosition {
  if (!self.superview || self.isApplyingSavedPosition) return;
  CGSize size = self.superview.bounds.size;
  if (size.width <= 0 || size.height <= 0) return;
  [NSUserDefaults.standardUserDefaults setDouble:self.center.x / size.width forKey:@"LuckySpeeder.positionX"];
  [NSUserDefaults.standardUserDefaults setDouble:self.center.y / size.height forKey:@"LuckySpeeder.positionY"];
}

- (void)saveCardPosition {
  if (!self.superview || !self.expanded) return;
  CGSize size = self.superview.bounds.size;
  if (size.width <= 0 || size.height <= 0) return;
  [NSUserDefaults.standardUserDefaults setDouble:self.center.x / size.width forKey:@"LuckySpeeder.cardPositionX"];
  [NSUserDefaults.standardUserDefaults setDouble:self.center.y / size.height forKey:@"LuckySpeeder.cardPositionY"];
}

- (void)expand {
  if (self.expanded) return;
  self.bubbleCenterBeforeExpand = self.center;
  self.hasBubbleCenterBeforeExpand = YES;
  self.expanded = YES;
  [self layoutCard];
  self.card.hidden = NO;
  self.card.alpha = 0;
  self.card.frame = CGRectMake(0, 0, kBubbleD, kBubbleD);
  self.bubble.hidden = YES;

  NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
  if ([defaults objectForKey:@"LuckySpeeder.cardPositionX"] && [defaults objectForKey:@"LuckySpeeder.cardPositionY"]) {
    self.center = CGPointMake([defaults doubleForKey:@"LuckySpeeder.cardPositionX"] * self.superview.bounds.size.width,
                              [defaults doubleForKey:@"LuckySpeeder.cardPositionY"] * self.superview.bounds.size.height);
  } else {
    self.center = CGPointMake(self.superview.bounds.size.width / 2.0, self.superview.bounds.size.height / 2.0);
  }

  [UIView animateWithDuration:0.24 delay:0 usingSpringWithDamping:0.88 initialSpringVelocity:0.4 options:UIViewAnimationOptionAllowUserInteraction animations:^{
    self.bounds = CGRectMake(0, 0, kCardW, kCardH);
    self.card.frame = self.bounds;
    self.card.alpha = 1;
    [self clampToVisibleArea];
  } completion:^(BOOL finished) {
    [self clampToVisibleArea];
    [self saveCardPosition];
  }];
}

- (void)collapse {
  if (!self.expanded) return;
  [self saveCardPosition];
  self.expanded = NO;
  self.bubble.hidden = NO;
  self.bubble.alpha = 0;
  CGPoint restoreCenter = self.hasBubbleCenterBeforeExpand ? self.bubbleCenterBeforeExpand : self.center;
  [UIView animateWithDuration:0.20 animations:^{
    self.bounds = CGRectMake(0, 0, kBubbleD, kBubbleD);
    self.center = restoreCenter;
    self.card.frame = self.bounds;
    self.card.alpha = 0;
    self.bubble.frame = self.bounds;
    self.bubble.alpha = 1;
  } completion:^(BOOL finished) {
    self.card.hidden = YES;
    self.hasBubbleCenterBeforeExpand = NO;
    [self savePosition];
  }];
}

- (void)clampToVisibleArea {
  if (!self.superview) return;
  UIEdgeInsets safe = self.superview.safeAreaInsets;
  CGFloat hw = self.bounds.size.width / 2, hh = self.bounds.size.height / 2;
  CGPoint c = self.center;
  c.x = MAX(hw + kEdge, MIN(c.x, self.superview.bounds.size.width - hw - kEdge));
  c.y = MAX(hh + safe.top + 4, MIN(c.y, self.superview.bounds.size.height - hh - safe.bottom - 4));
  self.center = c;
}

- (void)moveWithPan:(UIPanGestureRecognizer *)gesture snapToEdge:(BOOL)snap {
  if (!self.superview) return;
  if (gesture.state == UIGestureRecognizerStateBegan) self.dragStartCenter = self.center;
  if (gesture.state != UIGestureRecognizerStateChanged &&
      gesture.state != UIGestureRecognizerStateEnded &&
      gesture.state != UIGestureRecognizerStateCancelled) return;
  CGPoint t = [gesture translationInView:self.superview];
  CGFloat hw = self.bounds.size.width / 2, hh = self.bounds.size.height / 2;
  CGFloat maxX = self.superview.bounds.size.width - hw - kEdge;
  CGFloat maxY = self.superview.bounds.size.height - hh - self.superview.safeAreaInsets.bottom - 4;
  CGFloat minY = hh + self.superview.safeAreaInsets.top + 4;
  CGPoint c = CGPointMake(self.dragStartCenter.x + t.x, self.dragStartCenter.y + t.y);
  c.x = MAX(hw + kEdge, MIN(c.x, maxX));
  c.y = MAX(minY, MIN(c.y, maxY));
  self.center = c;
  if (gesture.state == UIGestureRecognizerStateEnded ||
      gesture.state == UIGestureRecognizerStateCancelled) {
    if (snap) {
      [self snapBubbleToNearestEdge];
    } else {
      [self saveCardPosition];
    }
  }
}

- (void)handleBubblePan:(UIPanGestureRecognizer *)gesture {
  [self moveWithPan:gesture snapToEdge:YES];
}

- (void)handleCardPan:(UIPanGestureRecognizer *)gesture {
  [self moveWithPan:gesture snapToEdge:NO];
}

- (void)snapBubbleToNearestEdge {
  if (!self.superview) return;
  CGFloat half = self.bounds.size.width / 2;
  CGFloat left = half + kEdge;
  CGFloat right = self.superview.bounds.size.width - half - kEdge;
  CGPoint target = self.center;
  target.x = (target.x < self.superview.bounds.size.width / 2) ? left : right;
  [UIView animateWithDuration:0.20 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction animations:^{
    self.center = target;
  } completion:^(BOOL finished) {
    [self savePosition];
  }];
}

- (void)setSpeedValue:(CGFloat)value {
  value = MAX(0.1, MIN(999.0, value));
  if (fabs(value - self.speed) < 0.0001) return;
  self.speed = value;
  UISelectionFeedbackGenerator *haptic = [[UISelectionFeedbackGenerator alloc] init];
  [haptic prepare];
  [haptic selectionChanged];
  [NSUserDefaults.standardUserDefaults setDouble:value forKey:@"LuckySpeeder.savedSpeed"];
  if (self.running) {
    NSError *error = nil;
    if (![[SpeedController sharedController] setSpeed:value error:&error]) {
      NSLog(@"[LuckySpeeder] Update speed failed: %@", error.localizedDescription);
    }
  }
  [self refreshUI];
}

- (void)chipTapped:(UIButton *)sender {
  [self setSpeedValue:LSPresets()[sender.tag].doubleValue];
}

- (CGFloat)tapAdjustmentStep { return self.speed <= 1.0 ? 0.1 : 1.0; }
- (void)minusTapped { [self setSpeedValue:self.speed - [self tapAdjustmentStep]]; }
- (void)plusTapped { [self setSpeedValue:self.speed + [self tapAdjustmentStep]]; }
- (void)resetTapped { [self setSpeedValue:1.0]; }

- (void)addRepeatGestureToButton:(UIButton *)button direction:(CGFloat)direction {
  UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleRepeatPress:)];
  longPress.minimumPressDuration = 0.38;
  longPress.cancelsTouchesInView = YES;
  longPress.allowableMovement = 12;
  button.tag = direction < 0 ? -1 : 1;
  [button addGestureRecognizer:longPress];
}

- (void)handleRepeatPress:(UILongPressGestureRecognizer *)gesture {
  if (gesture.state == UIGestureRecognizerStateBegan) {
    self.repeatDirection = gesture.view.tag;
    [self.repeatTimer invalidate];
    self.repeatTimer = [NSTimer timerWithTimeInterval:0.10 target:self selector:@selector(repeatSpeedStep) userInfo:nil repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:self.repeatTimer forMode:NSRunLoopCommonModes];
    [self repeatSpeedStep];
  } else if (gesture.state == UIGestureRecognizerStateEnded ||
             gesture.state == UIGestureRecognizerStateCancelled ||
             gesture.state == UIGestureRecognizerStateFailed) {
    [self.repeatTimer invalidate];
    self.repeatTimer = nil;
  }
}

- (void)repeatSpeedStep {
  CGFloat step = (self.speed <= 1.0) ? 0.1 : ((self.speed >= 100.0) ? 10.0 : ((self.speed >= 10.0) ? 2.0 : 0.5));
  [self setSpeedValue:self.speed + self.repeatDirection * step];
}

- (BOOL)isGestureProtectionEnabled {
  return ![NSUserDefaults.standardUserDefaults boolForKey:@"LuckySpeeder.disableGestureProtection"];
}

- (void)updateGestureProtectionButton {
  NSString *state = [self isGestureProtectionEnabled] ? @"开" : @"关";
  [self.gestureProtectionButton setTitle:[NSString stringWithFormat:@"滑动保护：%@  ·  拖动时临时使用 1×", state] forState:UIControlStateNormal];
  [self.gestureProtectionButton setTitleColor:[self isGestureProtectionEnabled] ? UIColor.systemTealColor : [UIColor colorWithWhite:1 alpha:0.55] forState:UIControlStateNormal];
}

- (void)toggleGestureProtection {
  BOOL enabled = [self isGestureProtectionEnabled];
  [NSUserDefaults.standardUserDefaults setBool:enabled forKey:@"LuckySpeeder.disableGestureProtection"];
  [self updateGestureProtectionButton];
}

- (void)appDidEnterBackground {
  if (!self.running || self.temporarilyPausedForBackground) return;
  NSError *error = nil;
  if ([[SpeedController sharedController] setSpeed:1.0 error:&error]) {
    self.temporarilyPausedForBackground = YES;
    [self refreshUI];
  } else {
    NSLog(@"[LuckySpeeder] Background speed pause failed: %@", error.localizedDescription);
  }
}

- (void)appWillEnterForeground {
  if (!self.running || !self.temporarilyPausedForBackground) return;
  NSError *error = nil;
  if ([[SpeedController sharedController] setSpeed:self.speed error:&error]) {
    self.temporarilyPausedForBackground = NO;
  } else {
    NSLog(@"[LuckySpeeder] Foreground speed restore failed: %@", error.localizedDescription);
  }
  [self refreshUI];
}

- (UIViewController *)presentingController {
  UIResponder *responder = self;
  while ((responder = [responder nextResponder])) {
    if ([responder isKindOfClass:UIViewController.class]) return (UIViewController *)responder;
  }
  UIWindow *window = self.window;
  UIViewController *controller = window.rootViewController;
  while (controller.presentedViewController) controller = controller.presentedViewController;
  return controller;
}

- (void)customSpeedTapped {
  UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"自定义速度" message:@"输入 0.1 到 999 之间的倍数" preferredStyle:UIAlertControllerStyleAlert];
  [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
    field.placeholder = @"例如 12.5";
    field.keyboardType = UIKeyboardTypeDecimalPad;
    field.text = [self formattedNumber:self.speed];
    field.clearButtonMode = UITextFieldViewModeWhileEditing;
  }];
  __weak typeof(self) weakSelf = self;
  [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) { weakSelf.hidden = NO; }]];
  [alert addAction:[UIAlertAction actionWithTitle:@"应用" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
    NSString *raw = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSString *normalized = [raw stringByReplacingOccurrencesOfString:@"," withString:@"."];
    NSScanner *scanner = [NSScanner scannerWithString:normalized];
    double value = 0;
    BOOL valid = normalized.length > 0 && [scanner scanDouble:&value] && scanner.isAtEnd && isfinite(value) && value >= 0.1 && value <= 999.0;
    if (!valid) {
      UIAlertController *error = [UIAlertController alertControllerWithTitle:@"倍数无效" message:@"请输入 0.1–999 之间的数字，例如 12.5。" preferredStyle:UIAlertControllerStyleAlert];
      [error addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { weakSelf.hidden = NO; }]];
      [[weakSelf presentingController] presentViewController:error animated:YES completion:nil];
      return;
    }
    [weakSelf setSpeedValue:value];
    weakSelf.hidden = NO;
  }]];
  self.hidden = YES; // The floating overlay sits above the game modal; hide it while the system alert and keyboard are active.
  [self.presentingController presentViewController:alert animated:YES completion:^{
    [alert.textFields.firstObject becomeFirstResponder];
  }];
}

- (void)playTapped {
  if (self.running) {
    [[SpeedController sharedController] stop];
    self.running = NO;
    self.temporarilyPausedForBackground = NO;
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic prepare]; [haptic impactOccurred];
  } else {
    NSError *error = nil;
    self.running = [[SpeedController sharedController] startWithSpeed:self.speed error:&error];
    if (self.running) {
      UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
      [haptic prepare]; [haptic impactOccurred];
    }
    if (!self.running && error) {
      UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"启动失败" message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
      [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];
      [[self presentingController] presentViewController:alert animated:YES completion:nil];
    }
  }
  [self refreshUI];
  if (self.hidden) self.hidden = NO;
}

- (NSString *)formattedNumber:(double)value {
  return [NSString stringWithFormat:@"%.3g", value];
}

- (NSString *)textForSpeed:(double)value {
  return [NSString stringWithFormat:@"%@×", [self formattedNumber:value]];
}

- (void)refreshUI {
  UIColor *accent = UIColor.systemTealColor;
  NSString *text = [self textForSpeed:self.speed];
  self.valueLabel.text = text;
  self.valueLabel.textColor = self.running ? accent : UIColor.whiteColor;
  self.bubbleLabel.text = text;
  self.bubbleLabel.textColor = self.running ? accent : UIColor.whiteColor;
  self.bubble.layer.borderColor = (self.running ? accent : [UIColor colorWithWhite:1 alpha:0.22]).CGColor;
  self.statusLabel.text = self.temporarilyPausedForBackground ? @"后台保护" : (self.running ? @"运行中" : @"已暂停");
  [self updateGestureProtectionButton];
  self.statusLabel.textColor = self.running ? accent : [UIColor colorWithWhite:1 alpha:0.48];
  for (UIButton *chip in self.chips) {
    BOOL selected = fabs(LSPresets()[chip.tag].doubleValue - self.speed) < 0.0001;
    chip.backgroundColor = selected ? [accent colorWithAlphaComponent:0.20] : [UIColor colorWithWhite:1 alpha:0.07];
    chip.layer.borderColor = selected ? [accent colorWithAlphaComponent:0.85].CGColor : [UIColor colorWithWhite:1 alpha:0.10].CGColor;
    [chip setTitleColor:selected ? accent : [UIColor colorWithWhite:1 alpha:0.82] forState:UIControlStateNormal];
  }
  UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightBold];
  [self.playButton setImage:[UIImage systemImageNamed:(self.running ? @"pause.fill" : @"play.fill") withConfiguration:cfg] forState:UIControlStateNormal];
  self.playButton.backgroundColor = self.running ? accent : [UIColor colorWithRed:0.10 green:0.62 blue:0.58 alpha:0.85];
}

@end
