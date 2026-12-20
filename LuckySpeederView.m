/*

MIT License

Copyright (c) 2024 kekeimiku
Copyright (c) 2024 ac0d3r

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

*/

#import "LuckySpeederView.h"
#import "SpeedController.h"

static NSArray<NSNumber *> *LSPresets(void) {
  static NSArray<NSNumber *> *presets;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    presets = @[ @1.5, @3, @5, @20, @100 ];
  });
  return presets;
}

static const CGFloat kCardW = 248;
static const CGFloat kCardH = 124;
static const CGFloat kBubbleD = 40;
static const CGFloat kEdge = 10;
static const NSTimeInterval kIdleInterval = 8.0;

@interface LuckySpeederView ()

@property(nonatomic, assign) BOOL expanded;
@property(nonatomic, assign) BOOL running;
@property(nonatomic, assign) CGFloat speed;
@property(nonatomic, assign) CGPoint dragStartCenter;
@property(nonatomic, strong) NSTimer *idleTimer;
@property(nonatomic, strong) UIView *bubble;
@property(nonatomic, strong) UILabel *bubbleLabel;
@property(nonatomic, strong) UIVisualEffectView *card;
@property(nonatomic, strong) UIImageView *spadeIcon;
@property(nonatomic, strong) UILabel *titleLabel;
@property(nonatomic, strong) UIButton *collapseButton;
@property(nonatomic, strong) NSMutableArray<UIButton *> *chips;
@property(nonatomic, strong) UIButton *minusButton;
@property(nonatomic, strong) UIButton *plusButton;
@property(nonatomic, strong) UIButton *playButton;
@property(nonatomic, strong) UILabel *valueLabel;

@end

@implementation LuckySpeederView

#pragma mark - Init

- (LuckySpeederView *)initWithSize:(CGSize)size {
  self = [super initWithFrame:CGRectMake(size.width - kBubbleD - 14, size.height / 4.0, kBubbleD, kBubbleD)];
  if (!self) return self;

  self.backgroundColor = [UIColor clearColor];
  self.speed = 5.0;
  self.chips = [NSMutableArray array];

  [self buildBubble];
  [self buildCard];
  [self refreshUI];

  UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
  [self addGestureRecognizer:pan];

  [self resetIdleTimer];
  return self;
}

#pragma mark - Build UI

- (void)buildBubble {
  CGFloat d = kBubbleD;

  self.bubble = [[UIView alloc] initWithFrame:self.bounds];
  self.bubble.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  self.bubble.backgroundColor = [UIColor colorWithWhite:0.10 alpha:0.86];
  self.bubble.layer.cornerRadius = d / 2;
  self.bubble.layer.borderWidth = 1.0;
  self.bubble.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.15].CGColor;

  self.bubbleLabel = [[UILabel alloc] initWithFrame:self.bubble.bounds];
  self.bubbleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  self.bubbleLabel.textAlignment = NSTextAlignmentCenter;
  self.bubbleLabel.font = [UIFont monospacedDigitSystemFontOfSize:10.5 weight:UIFontWeightSemibold];
  self.bubbleLabel.textColor = [UIColor whiteColor];
  self.bubbleLabel.adjustsFontSizeToFitWidth = YES;
  [self.bubble addSubview:self.bubbleLabel];

  UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(expand)];
  [self.bubble addGestureRecognizer:tap];

  [self addSubview:self.bubble];
}

- (UIButton *)circleButtonWithSymbol:(NSString *)name diameter:(CGFloat)dia {
  UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
  b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.08];
  b.layer.cornerRadius = dia / 2;
  UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:dia * 0.42 weight:UIImageSymbolWeightSemibold];
  [b setImage:[UIImage systemImageNamed:name withConfiguration:cfg] forState:UIControlStateNormal];
  b.tintColor = [UIColor colorWithWhite:1 alpha:0.92];
  return b;
}

- (void)buildCard {
  UIVisualEffectView *card = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
  card.layer.cornerRadius = 16;
  card.layer.masksToBounds = YES;
  card.hidden = YES;
  self.card = card;
  [self addSubview:card];

  UIView *host = card.contentView;

  self.spadeIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"suit.spade.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:10 weight:UIImageSymbolWeightBold]]];
  self.spadeIcon.tintColor = [UIColor systemTealColor];
  [host addSubview:self.spadeIcon];

  self.titleLabel = [[UILabel alloc] init];
  self.titleLabel.text = @"变速";
  self.titleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
  self.titleLabel.textColor = [UIColor colorWithWhite:1 alpha:0.55];
  [host addSubview:self.titleLabel];

  self.collapseButton = [UIButton buttonWithType:UIButtonTypeCustom];
  UIImageSymbolConfiguration *chevron = [UIImageSymbolConfiguration configurationWithPointSize:9 weight:UIImageSymbolWeightBold];
  [self.collapseButton setImage:[UIImage systemImageNamed:@"chevron.down" withConfiguration:chevron] forState:UIControlStateNormal];
  self.collapseButton.tintColor = [UIColor colorWithWhite:1 alpha:0.40];
  [self.collapseButton addTarget:self action:@selector(collapse) forControlEvents:UIControlEventTouchUpInside];
  [host addSubview:self.collapseButton];

  for (NSUInteger i = 0; i < LSPresets().count; i++) {
    UIButton *chip = [UIButton buttonWithType:UIButtonTypeCustom];
    chip.tag = (NSInteger)i;
    chip.layer.cornerRadius = 7;
    chip.layer.borderWidth = 1.0;
    chip.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:10.5 weight:UIFontWeightSemibold];
    [chip setTitle:[self textForSpeed:LSPresets()[i].doubleValue] forState:UIControlStateNormal];
    [chip addTarget:self action:@selector(chipTapped:) forControlEvents:UIControlEventTouchUpInside];
    [self.chips addObject:chip];
    [host addSubview:chip];
  }

  self.minusButton = [self circleButtonWithSymbol:@"minus" diameter:30];
  [self.minusButton addTarget:self action:@selector(minusTapped) forControlEvents:UIControlEventTouchUpInside];
  [host addSubview:self.minusButton];

  self.plusButton = [self circleButtonWithSymbol:@"plus" diameter:30];
  [self.plusButton addTarget:self action:@selector(plusTapped) forControlEvents:UIControlEventTouchUpInside];
  [host addSubview:self.plusButton];

  self.playButton = [self circleButtonWithSymbol:@"play.fill" diameter:36];
  [self.playButton addTarget:self action:@selector(playTapped) forControlEvents:UIControlEventTouchUpInside];
  [host addSubview:self.playButton];

  self.valueLabel = [[UILabel alloc] init];
  self.valueLabel.textAlignment = NSTextAlignmentCenter;
  self.valueLabel.font = [UIFont monospacedDigitSystemFontOfSize:16 weight:UIFontWeightSemibold];
  self.valueLabel.textColor = [UIColor whiteColor];
  self.valueLabel.adjustsFontSizeToFitWidth = YES;
  [host addSubview:self.valueLabel];

  UITapGestureRecognizer *doubleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(collapse)];
  doubleTap.numberOfTapsRequired = 2;
  doubleTap.cancelsTouchesInView = NO;
  [card addGestureRecognizer:doubleTap];
}

#pragma mark - Layout

- (void)layoutCard:(CGSize)size {
  CGFloat W = size.width;
  CGFloat pad = 12;

  self.spadeIcon.frame = CGRectMake(pad, 10, 11, 11);
  self.titleLabel.frame = CGRectMake(pad + 16, 7, 90, 17);
  self.collapseButton.frame = CGRectMake(W - pad - 20, 6, 20, 20);

  CGFloat chipY = 30, chipH = 24, gap = 6;
  CGFloat chipW = (W - pad * 2 - gap * 4) / 5.0;
  for (NSUInteger i = 0; i < self.chips.count; i++) {
    self.chips[i].frame = CGRectMake(pad + i * (chipW + gap), chipY, chipW, chipH);
  }

  CGFloat rowY = 62, rowH = 36;
  self.minusButton.frame = CGRectMake(pad, rowY + (rowH - 30) / 2, 30, 30);
  self.playButton.frame = CGRectMake(W - pad - 36, rowY, 36, 36);
  self.plusButton.frame = CGRectMake(W - pad - 36 - 7 - 30, rowY + (rowH - 30) / 2, 30, 30);

  CGFloat vx = pad + 30 + 8;
  self.valueLabel.frame = CGRectMake(vx, rowY, self.plusButton.frame.origin.x - vx - 8, rowH);
}

#pragma mark - Expand / Collapse

- (void)expand {
  if (self.expanded) return;
  self.expanded = YES;
  [self.idleTimer invalidate];

  CGFloat superW = self.superview ? self.superview.bounds.size.width : [UIScreen mainScreen].bounds.size.width;
  CGSize target = CGSizeMake(MIN(kCardW, superW - 2 * kEdge), kCardH);

  [self layoutCard:target];
  self.card.hidden = NO;
  self.card.frame = CGRectMake(0, 0, kBubbleD, kBubbleD);
  self.card.alpha = 0;
  self.bubble.hidden = YES;

  [UIView animateWithDuration:0.36 delay:0 usingSpringWithDamping:0.84 initialSpringVelocity:0.5 options:UIViewAnimationOptionAllowUserInteraction animations:^{
    self.bounds = CGRectMake(0, 0, target.width, target.height);
    self.card.frame = CGRectMake(0, 0, target.width, target.height);
    self.card.alpha = 1;
  } completion:^(BOOL finished) {
    [self clampCenterWithSize:target];
    [self resetIdleTimer];
  }];
}

- (void)collapse {
  if (!self.expanded) return;
  self.expanded = NO;
  [self.idleTimer invalidate];

  self.bubble.hidden = NO;
  self.bubble.alpha = 0;

  [UIView animateWithDuration:0.30 delay:0 usingSpringWithDamping:0.9 initialSpringVelocity:0.3 options:UIViewAnimationOptionAllowUserInteraction animations:^{
    self.bounds = CGRectMake(0, 0, kBubbleD, kBubbleD);
    self.card.frame = CGRectMake(0, 0, kBubbleD, kBubbleD);
    self.card.alpha = 0;
    self.bubble.frame = self.bounds;
    self.bubble.alpha = 1;
  } completion:^(BOOL finished) {
    self.card.hidden = YES;
    [self clampCenterWithSize:CGSizeMake(kBubbleD, kBubbleD)];
  }];
}

- (void)clampCenterWithSize:(CGSize)size {
  CGFloat superW = self.superview ? self.superview.bounds.size.width : [UIScreen mainScreen].bounds.size.width;
  CGFloat superH = self.superview ? self.superview.bounds.size.height : [UIScreen mainScreen].bounds.size.height;

  CGPoint c = self.center;
  c.x = MAX(size.width / 2 + kEdge, MIN(c.x, superW - size.width / 2 - kEdge));
  c.y = MAX(size.height / 2 + 26, MIN(c.y, superH - size.height / 2 - kEdge));

  if (!CGPointEqualToPoint(c, self.center)) {
    [UIView animateWithDuration:0.22 animations:^{
      self.center = c;
    }];
  }
}

#pragma mark - Drag

- (void)handlePan:(UIPanGestureRecognizer *)gesture {
  CGPoint translation = [gesture translationInView:self.superview];

  if (gesture.state == UIGestureRecognizerStateBegan) {
    self.dragStartCenter = self.center;
    [self.idleTimer invalidate];
    self.alpha = 1.0;
  }

  CGFloat hw = self.bounds.size.width / 2;
  CGFloat hh = self.bounds.size.height / 2;
  CGFloat superW = self.superview ? self.superview.bounds.size.width : [UIScreen mainScreen].bounds.size.width;
  CGFloat superH = self.superview ? self.superview.bounds.size.height : [UIScreen mainScreen].bounds.size.height;

  CGPoint c = CGPointMake(self.dragStartCenter.x + translation.x, self.dragStartCenter.y + translation.y);
  c.x = MAX(hw + kEdge, MIN(c.x, superW - hw - kEdge));
  c.y = MAX(hh + kEdge, MIN(c.y, superH - hh - kEdge));
  self.center = c;

  if (gesture.state == UIGestureRecognizerStateEnded || gesture.state == UIGestureRecognizerStateCancelled) {
    CGFloat targetX = self.center.x < superW / 2 ? hw + kEdge : superW - hw - kEdge;
    [UIView animateWithDuration:0.22 animations:^{
      self.center = CGPointMake(targetX, self.center.y);
    }];
    [self resetIdleTimer];
  }
}

#pragma mark - Actions

- (void)chipTapped:(UIButton *)sender {
  self.speed = LSPresets()[sender.tag].doubleValue;
  if (self.running) [[SpeedController sharedController] setSpeed:self.speed error:nil];
  [self refreshUI];
  [self resetIdleTimer];

  [UIView animateWithDuration:0.08 animations:^{
    sender.transform = CGAffineTransformMakeScale(0.92, 0.92);
  } completion:^(BOOL finished) {
    [UIView animateWithDuration:0.16 animations:^{
      sender.transform = CGAffineTransformIdentity;
    }];
  }];
}

- (void)minusTapped {
  CGFloat v = self.speed - 1.0;
  if (v < 0.1) v = 0.1;
  self.speed = v;
  if (self.running) [[SpeedController sharedController] setSpeed:v error:nil];
  [self refreshUI];
  [self resetIdleTimer];
}

- (void)plusTapped {
  CGFloat v = self.speed + 1.0;
  if (v > 999) v = 999;
  self.speed = v;
  if (self.running) [[SpeedController sharedController] setSpeed:v error:nil];
  [self refreshUI];
  [self resetIdleTimer];
}

- (void)playTapped {
  if (self.running) {
    [[SpeedController sharedController] stop];
    self.running = NO;
  } else {
    NSError *error = nil;
    self.running = [[SpeedController sharedController] startWithSpeed:self.speed error:&error];
    if (!self.running && error) {
      NSLog(@"[LuckySpeeder] Start failed: %@", error.localizedDescription);
    }
  }
  [self refreshUI];
  [self resetIdleTimer];

  [UIView animateWithDuration:0.08 animations:^{
    self.playButton.transform = CGAffineTransformMakeScale(0.9, 0.9);
  } completion:^(BOOL finished) {
    [UIView animateWithDuration:0.18 animations:^{
      self.playButton.transform = CGAffineTransformIdentity;
    }];
  }];
}

#pragma mark - Refresh

- (NSString *)textForSpeed:(double)v {
  if (fabs(v - round(v)) < 0.001) {
    return [NSString stringWithFormat:@"%.0f×", v];
  }
  return [NSString stringWithFormat:@"%.1f×", v];
}

- (void)refreshUI {
  UIColor *accent = [UIColor systemTealColor];
  NSString *text = [self textForSpeed:self.speed];

  self.valueLabel.text = text;
  self.valueLabel.textColor = self.running ? accent : [UIColor whiteColor];
  self.bubbleLabel.text = text;
  self.bubbleLabel.textColor = self.running ? accent : [UIColor whiteColor];

  self.bubble.layer.borderColor = (self.running ? accent : [UIColor colorWithWhite:1 alpha:0.15]).CGColor;
  self.bubble.layer.borderWidth = self.running ? 1.4 : 1.0;

  for (UIButton *chip in self.chips) {
    double p = LSPresets()[chip.tag].doubleValue;
    BOOL selected = fabs(p - self.speed) < 0.001;
    if (selected) {
      chip.backgroundColor = [accent colorWithAlphaComponent:0.20];
      chip.layer.borderColor = [accent colorWithAlphaComponent:0.90].CGColor;
      [chip setTitleColor:accent forState:UIControlStateNormal];
    } else {
      chip.backgroundColor = [UIColor colorWithWhite:1 alpha:0.07];
      chip.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.10].CGColor;
      [chip setTitleColor:[UIColor colorWithWhite:1 alpha:0.72] forState:UIControlStateNormal];
    }
  }

  UIImageSymbolConfiguration *playCfg = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightBold];
  UIImage *icon = [UIImage systemImageNamed:(self.running ? @"pause.fill" : @"play.fill") withConfiguration:playCfg];
  [self.playButton setImage:icon forState:UIControlStateNormal];
  self.playButton.backgroundColor = self.running ? accent : [UIColor colorWithWhite:1 alpha:0.12];
  self.playButton.tintColor = [UIColor whiteColor];
}

#pragma mark - Idle

- (void)resetIdleTimer {
  [self.idleTimer invalidate];
  if (!self.expanded) return;
  self.idleTimer = [NSTimer scheduledTimerWithTimeInterval:kIdleInterval target:self selector:@selector(onIdle) userInfo:nil repeats:NO];
}

- (void)onIdle {
  [self collapse];
}

- (void)dealloc {
  [self.idleTimer invalidate];
}

@end
