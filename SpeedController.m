#import "SpeedController.h"
#import "LuckySpeederWrap.h"
#import <math.h>

static NSString * const LSSpeedControllerErrorDomain = @"com.xiamucode.LuckySpeeder.SpeedController";

typedef NS_ENUM(NSInteger, LSSpeedControllerError) {
    LSSpeedControllerErrorInvalidSpeed = 1,
    LSSpeedControllerErrorHookInitialization = 2
};

@interface SpeedController ()
@property (nonatomic, readwrite) LSSpeedControllerState state;
@property (nonatomic, readwrite) double speed;
@end

@implementation SpeedController

+ (instancetype)sharedController {
    static SpeedController *controller;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        controller = [[self alloc] init];
    });
    return controller;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _state = LSSpeedControllerStateStopped;
        _speed = 1.0;
    }
    return self;
}

- (BOOL)isValidSpeed:(double)speed {
    return isfinite(speed) && speed >= 0.1 && speed <= 999.0;
}

- (BOOL)setSpeed:(double)speed error:(NSError **)error {
    @synchronized (self) {
        if (![self isValidSpeed:speed]) {
            if (error) {
                *error = [NSError errorWithDomain:LSSpeedControllerErrorDomain
                                             code:LSSpeedControllerErrorInvalidSpeed
                                         userInfo:@{NSLocalizedDescriptionKey:
                                             @"速度必须是 0.1 到 999 之间的有限数值。"}];
            }
            return NO;
        }

        self.speed = speed;
        if (self.state == LSSpeedControllerStateRunning) {
            updateSpeed((float)speed);
        }
        return YES;
    }
}

- (BOOL)startWithSpeed:(double)speed error:(NSError **)error {
    @synchronized (self) {
        if (![self isValidSpeed:speed]) {
            if (error) {
                *error = [NSError errorWithDomain:LSSpeedControllerErrorDomain
                                             code:LSSpeedControllerErrorInvalidSpeed
                                         userInfo:@{NSLocalizedDescriptionKey:
                                             @"速度必须是 0.1 到 999 之间的有限数值。"}];
            }
            return NO;
        }

        if (self.state == LSSpeedControllerStateRunning) {
            self.speed = speed;
            updateSpeed((float)speed);
            return YES;
        }

        int result = initHook();
        if (result != HOOK_SUCCESS) {
            self.state = LSSpeedControllerStateError;
            if (error) {
                *error = [NSError errorWithDomain:LSSpeedControllerErrorDomain
                                             code:LSSpeedControllerErrorHookInitialization
                                         userInfo:@{NSLocalizedDescriptionKey:
                                             [NSString stringWithFormat:@"初始化时间接口失败（错误码：%d）。", result]}];
            }
            return NO;
        }

        self.speed = speed;
        updateSpeed((float)speed);
        self.state = LSSpeedControllerStateRunning;
        return YES;
    }
}

- (void)stop {
    @synchronized (self) {
        if (self.state == LSSpeedControllerStateRunning ||
            self.state == LSSpeedControllerStateError) {
            // resetHook also resynchronises the virtual clock to real
            // time, dropping any accumulated offset (see LuckySpeeder.c).
            resetHook();
        }
        self.state = LSSpeedControllerStateStopped;
    }
}

- (double)clockOffsetSeconds {
    return clockOffsetSeconds();
}

- (void)resyncClock {
    resyncClock();
}

@end
