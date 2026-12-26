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
  dispatch_once(&once, ^{ values = @[ @0.5, @1, @2, @5, @10 ]; });
  return values;
}

static const CGFloat kBubbleD = 30.0;
static const CGFloat kCardW = 232.0;
static const CGFloat kCardH = 196.0;
static const CGFloat kEdge = 5.0;

@interface LuckySpeederView ()
@property(nonatomic, assign) BOOL expanded;
@property(nonatomic, assign) BOOL running;
@property(nonatomic, assign) CGFloat speed;
@property(nonatomic, assign) CGPoint dragStartCenter;
@property(nonatomic, weak) UIView *dragTarget;
@property(nonatomic, assign) NSUInteger transitionGeneration;
@property(nonatomic, assign) BOOL didPlaceInitialPosition;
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
@property(nonatomic, strong) UILabel *offsetLabel;
@property(nonatomic, strong) UIButton *syncButton;
@property(nonatomic, strong) NSTimer *offsetTimer;
@property(nonatomic, assign) BOOL hookFailed;
@property(nonatomic, strong) NSTimer *repeatTimer;
@property(nonatomic, assign) CGFloat repeatDirection;
@property(nonatomic, assign) BOOL temporarilyPausedForBackground;
@end

@implementation LuckySpeederView

- (void)dealloc {
  [self.repeatTimer invalidate];
  [self.offsetTimer invalidate];
  [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (LuckySpeederView *)initWithSize:(CGSize)size {
  // This view is a full-window transparent container. The bubble and the
  // card are independent subviews with their own positions, so the bubble
  // can stay visible (and tappable) while the card is open. hitTest below
  // lets every touch outside the bubble/card fall through to the game.
  self = [super initWithFrame:CGRectMake(0, 0, size.width, size.height)];
  if (!self) return nil;
  self.backgroundColor = UIColor.clearColor;
  self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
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

// The container covers the whole window, so only the bubble and the open
// card may claim touches; everything else belongs to the game underneath.
// The bubble is checked first so it stays tappable even if the card is
// dragged underneath it.
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
  if (self.hidden || self.alpha < 0.01) return nil;
  if (!self.bubble.hidden && CGRectContainsPoint(self.bubble.frame, point)) {
    return [self.bubble hitTest:[self convertPoint:point toView:self.bubble] withEvent:event] ?: self.bubble;
  }
  if (self.expanded && !self.card.hidden && CGRectContainsPoint(self.card.frame, point)) {
    return [self.card hitTest:[self convertPoint:point toView:self.card] withEvent:event];
  }
  return nil;
}

- (void)layoutSubviews {
  [super layoutSubviews];
  // Keep both pieces on screen across rotation / window size changes.
  if (self.didPlaceInitialPosition) {
    [self clampViewToVisibleArea:self.bubble];
    [self clampViewToVisibleArea:self.card];
  }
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
  self.bubble = [[UIView alloc] initWithFrame:CGRectMake(0, 0, kBubbleD, kBubbleD)];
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
  UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(toggleCard)];
  [tap requireGestureRecognizerToFail:bubblePan];
  [self.bubble addGestureRecognizer:tap];
  // Double-tap resets to 1x. The single tap is deliberately NOT made to
  // wait for the double tap to fail: that would delay every panel
  // open/close by ~0.3s. Instead a double tap toggles the card twice
  // (open+close or close+open, net state unchanged, brief flicker) and
  // then resets the speed.
  UITapGestureRecognizer *doubleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(bubbleDoubleTapped)];
  doubleTap.numberOfTapsRequired = 2;
  [doubleTap requireGestureRecognizerToFail:bubblePan];
  [self.bubble addGestureRecognizer:doubleTap];
  [self addSubview:self.bubble];
}

- (void)buildCard {
  self.card = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterialDark]];
  self.card.frame = CGRectMake(0, 0, kCardW, kCardH);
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

  self.offsetLabel = [[UILabel alloc] init];
  self.offsetLabel.font = [UIFont monospacedDigitSystemFontOfSize:10 weight:UIFontWeightMedium];
  self.offsetLabel.textColor = [UIColor colorWithWhite:1 alpha:0.72];
  [host addSubview:self.offsetLabel];

  self.syncButton = [UIButton buttonWithType:UIButtonTypeSystem];
  self.syncButton.backgroundColor = [UIColor colorWithWhite:1 alpha:0.09];
  self.syncButton.layer.cornerRadius = 8;
  self.syncButton.titleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
  [self.syncButton setTitle:@"同步时钟" forState:UIControlStateNormal];
  [self.syncButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
  [self.syncButton addTarget:self action:@selector(syncClockTapped) forControlEvents:UIControlEventTouchUpInside];
  [self addPressFeedbackToControl:self.syncButton];
  [host addSubview:self.syncButton];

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

  CGFloat gap = 4, chipW = (w - pad * 2 - gap * (self.chips.count - 1)) / self.chips.count;
  for (NSUInteger i = 0; i < self.chips.count; i++) {
    self.chips[i].frame = CGRectMake(pad + i * (chipW + gap), 27, chipW, 22);
  }

  self.minusButton.frame = CGRectMake(pad, 53, 36, 36);
  self.plusButton.frame = CGRectMake(pad + 40, 53, 36, 36);
  self.resetButton.frame = CGRectMake(pad + 80, 56, 30, 30);
  self.playButton.frame = CGRectMake(w - pad - 32, 54, 32, 32);
  self.valueLabel.frame = CGRectMake(124, 53, w - 124 - 49, 34);
  self.customButton.frame = CGRectMake(pad, 94, w - pad * 2, 27);
  self.offsetLabel.frame = CGRectMake(pad, 126, w - pad * 2 - 76, 24);
  self.syncButton.frame = CGRectMake(w - pad - 72, 126, 72, 24);
  self.gestureProtectionButton.frame = CGRectMake(pad, 156, w - pad * 2, 22);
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
  if (!self.superview || self.didPlaceInitialPosition) return;
  self.didPlaceInitialPosition = YES;
  // Match the window exactly; subview positions below are in window
  // coordinates. Positions are session-only: every fresh injection (game
  // restart) starts from these defaults instead of restoring the last
  // dragged position. The saved speed still persists across restarts.
  self.frame = self.superview.bounds;
  self.bubble.center = CGPointMake(self.bounds.size.width - kBubbleD / 2.0 - kEdge,
                                   self.bounds.size.height * 0.30);
  self.card.center = CGPointMake(self.bounds.size.width / 2.0, self.bounds.size.height / 2.0);
  [self clampViewToVisibleArea:self.bubble];
  [self clampViewToVisibleArea:self.card];
  [self bringSubviewToFront:self.bubble];
  [self snapBubbleToNearestEdge];
}

// Tapping the bubble toggles the card; the bubble itself never disappears.
- (void)toggleCard {
  if (self.expanded) {
    [self collapse];
  } else {
    [self expand];
  }
}

- (void)bubbleDoubleTapped {
  [self setSpeedValue:1.0];
}

- (NSString *)textForOffset:(double)offset {
  double magnitude = fabs(offset);
  NSString *sign = offset < 0 ? @"-" : @"+";
  if (magnitude >= 60.0) {
    return [NSString stringWithFormat:@"%@%dm %02ds", sign,
            (int)(magnitude / 60.0), (int)fmod(magnitude, 60.0)];
  }
  return [NSString stringWithFormat:@"%@%.1fs", sign, magnitude];
}

- (void)updateOffsetLabel {
  double offset = [[SpeedController sharedController] clockOffsetSeconds];
  self.offsetLabel.text = [NSString stringWithFormat:@"时钟偏移 %@", [self textForOffset:offset]];
}

- (void)syncClockTapped {
  // Align the virtual clock with real time but keep the multiplier
  // running; this is not a stop.
  [[SpeedController sharedController] resyncClock];
  [self updateOffsetLabel];
  UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
  [haptic prepare]; [haptic impactOccurred];
}

- (void)expand {
  if (self.expanded) return;
  self.expanded = YES;
  [self updateOffsetLabel];
  if (!self.offsetTimer) {
    __weak typeof(self) weakSelf = self;
    self.offsetTimer = [NSTimer timerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *timer) {
      [weakSelf updateOffsetLabel];
    }];
    [[NSRunLoop mainRunLoop] addTimer:self.offsetTimer forMode:NSRunLoopCommonModes];
  }
  NSUInteger generation = ++self.transitionGeneration;
  [self layoutCard];
  [self clampViewToVisibleArea:self.card];
  self.card.hidden = NO;
  self.card.alpha = 0;
  self.card.transform = CGAffineTransformMakeScale(0.85, 0.85);
  // Keep the bubble above the card so it stays visible and tappable even
  // when the card is dragged underneath it.
  [self bringSubviewToFront:self.bubble];

  [UIView animateWithDuration:0.24 delay:0 usingSpringWithDamping:0.88 initialSpringVelocity:0.4 options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState animations:^{
    self.card.alpha = 1;
    self.card.transform = CGAffineTransformIdentity;
  } completion:^(BOOL finished) {
    // Ignore completions from a superseded expand/collapse (rapid taps).
    if (generation != self.transitionGeneration || !self.expanded) return;
    [self clampViewToVisibleArea:self.card];
  }];
}

- (void)collapse {
  if (!self.expanded) return;
  self.expanded = NO;
  [self.offsetTimer invalidate];
  self.offsetTimer = nil;
  NSUInteger generation = ++self.transitionGeneration;
  [UIView animateWithDuration:0.20 delay:0 options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState animations:^{
    self.card.alpha = 0;
    self.card.transform = CGAffineTransformMakeScale(0.85, 0.85);
  } completion:^(BOOL finished) {
    if (generation != self.transitionGeneration || self.expanded) return;
    self.card.hidden = YES;
    self.card.transform = CGAffineTransformIdentity;
  }];
}

- (void)clampViewToVisibleArea:(UIView *)view {
  UIEdgeInsets safe = self.safeAreaInsets;
  CGFloat hw = view.bounds.size.width / 2, hh = view.bounds.size.height / 2;
  CGPoint c = view.center;
  c.x = MAX(hw + kEdge, MIN(c.x, self.bounds.size.width - hw - kEdge));
  c.y = MAX(hh + safe.top + 4, MIN(c.y, self.bounds.size.height - hh - safe.bottom - 4));
  view.center = c;
}

- (void)moveView:(UIView *)view withPan:(UIPanGestureRecognizer *)gesture snapToEdge:(BOOL)snap {
  if (gesture.state == UIGestureRecognizerStateBegan) {
    self.dragTarget = view;
    self.dragStartCenter = view.center;
  }
  if (self.dragTarget != view) return;
  if (gesture.state != UIGestureRecognizerStateChanged &&
      gesture.state != UIGestureRecognizerStateEnded &&
      gesture.state != UIGestureRecognizerStateCancelled) return;
  CGPoint t = [gesture translationInView:self];
  view.center = CGPointMake(self.dragStartCenter.x + t.x, self.dragStartCenter.y + t.y);
  [self clampViewToVisibleArea:view];
  if (gesture.state == UIGestureRecognizerStateEnded ||
      gesture.state == UIGestureRecognizerStateCancelled) {
    self.dragTarget = nil;
    if (snap) {
      [self snapBubbleToNearestEdge];
    }
  }
}

- (void)handleBubblePan:(UIPanGestureRecognizer *)gesture {
  [self moveView:self.bubble withPan:gesture snapToEdge:YES];
}

- (void)handleCardPan:(UIPanGestureRecognizer *)gesture {
  [self moveView:self.card withPan:gesture snapToEdge:NO];
}

- (void)snapBubbleToNearestEdge {
  CGFloat half = kBubbleD / 2;
  CGFloat left = half + kEdge;
  CGFloat right = self.bounds.size.width - half - kEdge;
  CGPoint target = self.bubble.center;
  target.x = (target.x < self.bounds.size.width / 2) ? left : right;
  [UIView animateWithDuration:0.20 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction animations:^{
    self.bubble.center = target;
  } completion:nil];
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

// Speeds form a ladder and +/- move to the neighbouring rung, so one step
// up followed by one step down always returns to the starting value
// (previously 1.1x minus dropped straight to 0.1x). Tap ladder: 0.1 steps
// up to 2x, then 1 steps. Long-press ladder is coarser: 0.1 to 2x, 0.5 to
// 10x, 2 to 100x, then 10. Custom values snap to the next rung.
- (CGFloat)speedBySteppingDirection:(CGFloat)direction repeat:(BOOL)repeat {
  const double eps = 1e-6;
  double s = self.speed;
  double next;
  if (direction > 0) {
    if (s < 2.0 - eps) next = (floor((s + eps) * 10.0) + 1.0) / 10.0;
    else if (!repeat) next = floor(s + eps) + 1.0;
    else if (s < 10.0 - eps) next = (floor((s + eps) * 2.0) + 1.0) / 2.0;
    else if (s < 100.0 - eps) next = floor((s + eps) / 2.0) * 2.0 + 2.0;
    else next = floor((s + eps) / 10.0) * 10.0 + 10.0;
  } else {
    if (s <= 2.0 + eps) next = (ceil((s - eps) * 10.0) - 1.0) / 10.0;
    else if (!repeat) next = ceil(s - eps) - 1.0;
    else if (s <= 10.0 + eps) next = (ceil((s - eps) * 2.0) - 1.0) / 2.0;
    else if (s <= 100.0 + eps) next = ceil((s - eps) / 2.0) * 2.0 - 2.0;
    else next = ceil((s - eps) / 10.0) * 10.0 - 10.0;
  }
  return (CGFloat)(round(next * 10.0) / 10.0);
}
- (void)minusTapped { [self setSpeedValue:[self speedBySteppingDirection:-1 repeat:NO]]; }
- (void)plusTapped { [self setSpeedValue:[self speedBySteppingDirection:1 repeat:NO]]; }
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
  [self setSpeedValue:[self speedBySteppingDirection:self.repeatDirection repeat:YES]];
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
  UIViewController *controller = nil;
  UIResponder *responder = self;
  while ((responder = [responder nextResponder])) {
    if ([responder isKindOfClass:UIViewController.class]) {
      controller = (UIViewController *)responder;
      break;
    }
  }
  if (!controller) controller = self.window.rootViewController;
  // Present from the topmost controller: presenting on one that already
  // has a presented controller fails silently.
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
      UIViewController *errorPresenter = [weakSelf presentingController];
      if (errorPresenter) {
        [errorPresenter presentViewController:error animated:YES completion:nil];
      } else {
        weakSelf.hidden = NO;
      }
      return;
    }
    [weakSelf setSpeedValue:value];
    weakSelf.hidden = NO;
  }]];
  UIViewController *presenter = [self presentingController];
  if (!presenter) return; // Nothing to present from: keep the overlay visible.
  self.hidden = YES; // The floating overlay sits above the game modal; hide it while the system alert and keyboard are active.
  [presenter presentViewController:alert animated:YES completion:^{
    if (presenter.presentedViewController == alert) {
      [alert.textFields.firstObject becomeFirstResponder];
    } else {
      // Presentation did not take effect; do not leave the overlay hidden.
      weakSelf.hidden = NO;
    }
  }];
}

- (void)playTapped {
  if (self.running) {
    [[SpeedController sharedController] stop];
    self.running = NO;
    self.hookFailed = NO;
    self.temporarilyPausedForBackground = NO;
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic prepare]; [haptic impactOccurred];
  } else {
    NSError *error = nil;
    self.running = [[SpeedController sharedController] startWithSpeed:self.speed error:&error];
    self.hookFailed = !self.running &&
        [SpeedController sharedController].state == LSSpeedControllerStateError;
    if (self.running) {
      UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
      [haptic prepare]; [haptic impactOccurred];
    }
    if (!self.running && error) {
      UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"启动失败" message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
      [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];
      UIViewController *presenter = [self presentingController];
      if (presenter) [presenter presentViewController:alert animated:YES completion:nil];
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
  self.bubble.layer.borderColor = (self.hookFailed ? UIColor.systemRedColor
      : (self.running ? accent : [UIColor colorWithWhite:1 alpha:0.22])).CGColor;
  self.statusLabel.text = self.hookFailed ? @"启动失败"
      : (self.temporarilyPausedForBackground ? @"后台保护" : (self.running ? @"运行中" : @"已暂停"));
  [self updateGestureProtectionButton];
  self.statusLabel.textColor = self.hookFailed ? UIColor.systemRedColor
      : (self.running ? accent : [UIColor colorWithWhite:1 alpha:0.48]);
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
