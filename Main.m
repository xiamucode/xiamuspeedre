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
#import "LuckySpeeder.h"
#import <objc/runtime.h>

extern UIApplication *UIApp;
static LuckySpeederView *luckyspeederview;

static void (*original_bringSubviewToFront)(UIWindow *self, SEL _cmd, UIView *view) = NULL;
static void (*original_addSubview)(UIWindow *self, SEL _cmd, UIView *view) = NULL;
static void (*original_sendEvent)(UIWindow *self, SEL _cmd, UIEvent *event) = NULL;

static void my_bringSubviewToFront(UIWindow *self, SEL _cmd, UIView *view) {
  original_bringSubviewToFront(self, _cmd, view);
  if (luckyspeederview && view != luckyspeederview)
    [self bringSubviewToFront:luckyspeederview];
}

static void my_addSubview(UIWindow *self, SEL _cmd, UIView *view) {
  original_addSubview(self, _cmd, view);
  if (luckyspeederview && view != luckyspeederview)
    [self bringSubviewToFront:luckyspeederview];
}

// While the user is dragging on screen, briefly drop the time scale back to
// 1x so the game computes swipe velocity with real deltas. Without this,
// page turning / flick scrolling dies at high multipliers.
static void my_sendEvent(UIWindow *self, SEL _cmd, UIEvent *event) {
  if (event.type == UIEventTypeTouches) {
    for (UITouch *touch in event.allTouches) {
      if (touch.phase != UITouchPhaseMoved) continue;
      CGPoint nowP = [touch locationInView:nil];
      CGPoint prevP = [touch previousLocationInView:nil];
      CGFloat dx = nowP.x - prevP.x, dy = nowP.y - prevP.y;
      if (dx * dx + dy * dy >= 16.0) { // real drag (>=4pt), taps are untouched
        set_input_pause();
        break;
      }
    }
  }
  original_sendEvent(self, _cmd, event);
}

static void swizzleMethod(Class class, SEL originalSelector, IMP swizzledImplementation, IMP *originalImplementation) {
  Method originalMethod = class_getInstanceMethod(class, originalSelector);
  *originalImplementation = method_getImplementation(originalMethod);
  method_setImplementation(originalMethod, swizzledImplementation);
}

static void injectLuckySpeederView(void) {
  Class windowClass = [UIWindow class];
  swizzleMethod(windowClass, @selector(bringSubviewToFront:), (IMP)my_bringSubviewToFront, (IMP *)&original_bringSubviewToFront);
  swizzleMethod(windowClass, @selector(addSubview:), (IMP)my_addSubview, (IMP *)&original_addSubview);
  swizzleMethod(windowClass, @selector(sendEvent:), (IMP)my_sendEvent, (IMP *)&original_sendEvent);

  UIWindow *keyWindow = nil;
  for (UIScene *scene in UIApp.connectedScenes) {
    if ([scene isKindOfClass:[UIWindowScene class]]) {
      UIWindowScene *windowScene = (UIWindowScene *)scene;
      for (UIWindow *window in windowScene.windows) {
        if (window.isKeyWindow) {
          keyWindow = window;
          break;
        }
      }
    }
    if (keyWindow)
      break;
  }

  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    luckyspeederview = [[LuckySpeederView alloc] initWithSize:keyWindow.bounds.size];
  });

  if (!luckyspeederview.superview) {
    [keyWindow addSubview:luckyspeederview];
    [keyWindow bringSubviewToFront:luckyspeederview];
  }
}

static void UIApplicationDidFinishLaunching(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
    injectLuckySpeederView();
  });
}

__attribute__((constructor)) static void initialize(void) {
  CFNotificationCenterAddObserver(
      CFNotificationCenterGetLocalCenter(), NULL,
      UIApplicationDidFinishLaunching,
      (CFStringRef)UIApplicationDidFinishLaunchingNotification, NULL,
      CFNotificationSuspensionBehaviorCoalesce);
}
