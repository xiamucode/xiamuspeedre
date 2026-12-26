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
static NSMapTable<UITouch *, NSValue *> *trackedTouchStartPoints;
static NSHashTable<UITouch *> *activeDragTouches;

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
    static dispatch_once_t touchSetOnce;
    dispatch_once(&touchSetOnce, ^{
      trackedTouchStartPoints = [NSMapTable strongToStrongObjectsMapTable];
      activeDragTouches = [NSHashTable hashTableWithOptions:NSPointerFunctionsStrongMemory |
                                                           NSPointerFunctionsObjectPointerPersonality];
    });

    for (UITouch *touch in event.allTouches) {
      if (touch.phase == UITouchPhaseBegan) {
        [trackedTouchStartPoints setObject:[NSValue valueWithCGPoint:[touch locationInView:nil]] forKey:touch];
      } else if (touch.phase == UITouchPhaseMoved) {
        NSValue *startValue = [trackedTouchStartPoints objectForKey:touch];
        if (startValue &&
            ![NSUserDefaults.standardUserDefaults boolForKey:@"LuckySpeeder.disableGestureProtection"]) {
          CGPoint start = startValue.CGPointValue;
          CGPoint now = [touch locationInView:nil];
          CGFloat dx = now.x - start.x, dy = now.y - start.y;
          if (dx * dx + dy * dy >= 4.0) {
            [activeDragTouches addObject:touch];
            set_input_pause();
          }
        }
      } else if (touch.phase == UITouchPhaseEnded ||
                 touch.phase == UITouchPhaseCancelled) {
        if ([activeDragTouches containsObject:touch] &&
            ![NSUserDefaults.standardUserDefaults boolForKey:@"LuckySpeeder.disableGestureProtection"])
          set_input_pause(); // brief 1x grace period for the release/fling
        [activeDragTouches removeObject:touch];
        [trackedTouchStartPoints removeObjectForKey:touch];
      }
    }
  }
  original_sendEvent(self, _cmd, event);
}

static BOOL swizzleMethod(Class targetClass, SEL originalSelector,
                          IMP swizzledImplementation,
                          IMP *originalImplementation) {
  if (!targetClass || !originalSelector || !swizzledImplementation ||
      !originalImplementation) {
    return NO;
  }

  Method originalMethod = class_getInstanceMethod(targetClass, originalSelector);
  if (!originalMethod) {
    return NO;
  }

  IMP original = method_getImplementation(originalMethod);
  if (!original) {
    return NO;
  }

  *originalImplementation = original;
  method_setImplementation(originalMethod, swizzledImplementation);
  return YES;
}

static void injectLuckySpeederView(void) {
  if (!UIApp) return;

  static dispatch_once_t swizzleOnce;
  static BOOL swizzleSucceeded = NO;
  dispatch_once(&swizzleOnce, ^{
    Class windowClass = [UIWindow class];
    // Preflight all selectors before changing any implementation.
    BOOL selectorsAvailable =
        class_getInstanceMethod(windowClass, @selector(bringSubviewToFront:)) &&
        class_getInstanceMethod(windowClass, @selector(addSubview:)) &&
        class_getInstanceMethod(windowClass, @selector(sendEvent:));

    if (selectorsAvailable) {
      BOOL a = swizzleMethod(windowClass, @selector(bringSubviewToFront:),
                             (IMP)my_bringSubviewToFront,
                             (IMP *)&original_bringSubviewToFront);
      BOOL b = a && swizzleMethod(windowClass, @selector(addSubview:),
                             (IMP)my_addSubview,
                             (IMP *)&original_addSubview);
      BOOL c = b && swizzleMethod(windowClass, @selector(sendEvent:),
                             (IMP)my_sendEvent,
                             (IMP *)&original_sendEvent);
      swizzleSucceeded = a && b && c;
      if (!swizzleSucceeded) {
        if (c && original_sendEvent)
          method_setImplementation(class_getInstanceMethod(windowClass, @selector(sendEvent:)), (IMP)original_sendEvent);
        if (b && original_addSubview)
          method_setImplementation(class_getInstanceMethod(windowClass, @selector(addSubview:)), (IMP)original_addSubview);
        if (a && original_bringSubviewToFront)
          method_setImplementation(class_getInstanceMethod(windowClass, @selector(bringSubviewToFront:)), (IMP)original_bringSubviewToFront);
        original_bringSubviewToFront = NULL;
        original_addSubview = NULL;
        original_sendEvent = NULL;
      }
    }
  });

  if (!swizzleSucceeded) {
    NSLog(@"[LuckySpeeder] UIWindow method setup failed; overlay not installed.");
    return;
  }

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

  // A scene may not have an active key window yet. Do not consume the
  // one-time view initialization in that state; a later activation can retry.
  if (!keyWindow) return;

  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    luckyspeederview = [[LuckySpeederView alloc] initWithSize:keyWindow.bounds.size];
  });

  // Migrate the overlay when the key window changes (multi-scene apps,
  // popup windows): it must live in the current key window, not stay
  // behind in whichever window it was first injected into. Rotation /
  // size changes within a window are handled by the view's
  // layoutSubviews clamping.
  if (luckyspeederview.superview != keyWindow) {
    [luckyspeederview removeFromSuperview];
    luckyspeederview.frame = keyWindow.bounds;
    [keyWindow addSubview:luckyspeederview];
    [keyWindow bringSubviewToFront:luckyspeederview];
  }
}

static id activeObserver;
static id keyWindowObserver;

static void UIApplicationDidFinishLaunching(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
  dispatch_async(dispatch_get_main_queue(), ^{
    if (!activeObserver) {
      activeObserver = [[NSNotificationCenter defaultCenter]
          addObserverForName:UIApplicationDidBecomeActiveNotification
                      object:nil
                       queue:[NSOperationQueue mainQueue]
                  usingBlock:^(NSNotification *notification) {
        injectLuckySpeederView();
      }];
    }
    if (!keyWindowObserver) {
      // A new key window (scene switch, popup window) should pull the
      // overlay over immediately, not only on the next activation.
      keyWindowObserver = [[NSNotificationCenter defaultCenter]
          addObserverForName:UIWindowDidBecomeKeyNotification
                      object:nil
                       queue:[NSOperationQueue mainQueue]
                  usingBlock:^(NSNotification *notification) {
        injectLuckySpeederView();
      }];
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
      injectLuckySpeederView();
    });
  });
}

__attribute__((constructor)) static void initialize(void) {
  CFNotificationCenterAddObserver(
      CFNotificationCenterGetLocalCenter(), NULL,
      UIApplicationDidFinishLaunching,
      (CFStringRef)UIApplicationDidFinishLaunchingNotification, NULL,
      CFNotificationSuspensionBehaviorCoalesce);
}
