#import <Foundation/Foundation.h>
#import <math.h>

// DHDevicePushTypeMuslimCount has a nested timestamp in Unix seconds.
// The envelope timestamp is in milliseconds and belongs to another clock.
static inline NSDictionary *PicniqueRingCountPayload(id item, NSDate *received) {
    if (![item isKindOfClass:NSDictionary.class]) return nil;
    NSNumber *value = item[@"value"];
    NSNumber *time = item[@"timestamp"];
    if (![value isKindOfClass:NSNumber.class] || ![time isKindOfClass:NSNumber.class]) return nil;
    if (!isfinite(value.doubleValue) || value.doubleValue < 0 ||
        value.doubleValue != value.longLongValue || !isfinite(time.doubleValue) ||
        time.doubleValue < 0 || time.doubleValue >= 1e12) return nil;
    return @{
        @"timestampSec": @(time.longLongValue),
        @"count": @(value.longLongValue),
        @"receivedAtMs": @((long long)(received.timeIntervalSince1970 * 1000))
    };
}

// Only documented binary responses qualify as evidence for changing state.
static inline NSNumber *PicniqueCountState(id data) {
    if (![data isKindOfClass:NSNumber.class]) return nil;
    if ([data isEqualToNumber:@0]) return @NO;
    if ([data isEqualToNumber:@1]) return @YES;
    return nil;
}
