#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, LSSpeedControllerState) {
    LSSpeedControllerStateStopped = 0,
    LSSpeedControllerStateRunning,
    LSSpeedControllerStateError
};

@interface SpeedController : NSObject

@property (nonatomic, readonly) LSSpeedControllerState state;
@property (nonatomic, readonly) double speed;

+ (instancetype)sharedController;
- (BOOL)startWithSpeed:(double)speed error:(NSError * _Nullable * _Nullable)error;
- (BOOL)setSpeed:(double)speed error:(NSError * _Nullable * _Nullable)error;
- (void)stop;

@end

NS_ASSUME_NONNULL_END
