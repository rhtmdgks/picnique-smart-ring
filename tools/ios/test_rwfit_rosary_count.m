#import "../../third_party/rwfit_ble/ios/rwfit_ble/Sources/rwfit_ble/PicniqueRingCount.h"
#include <assert.h>

int main(void) {
    @autoreleasepool {
        assert(PicniqueCountState(nil) == nil);
        assert(PicniqueCountState(@"0") == nil);
        assert(PicniqueCountState(@2) == nil);
        assert(PicniqueCountState(@0.1) == nil);
        assert([PicniqueCountState(@0) isEqual:@NO]);
        assert([PicniqueCountState(@1) isEqual:@YES]);
        assert([PicniqueCountState(@NO) isEqual:@NO]);
        assert([PicniqueCountState(@YES) isEqual:@YES]);
        NSDate *received = [NSDate dateWithTimeIntervalSince1970:1800000000.5];
        NSDictionary *push = @{@"timestamp": @1799999820.0, @"value": @73.0};
        NSDictionary *payload = PicniqueRingCountPayload(push, received);
        assert([payload[@"timestampSec"] isEqual:@1799999820]);
        assert([payload[@"count"] isEqual:@73]);
        assert([payload[@"receivedAtMs"] isEqual:@1800000000500LL]);
        assert(!CFNumberIsFloatType((__bridge CFNumberRef)payload[@"timestampSec"]));
        assert(!CFNumberIsFloatType((__bridge CFNumberRef)payload[@"count"]));
        assert(PicniqueRingCountPayload(@1, received) == nil);
        assert(PicniqueRingCountPayload(@{@"value": @1}, received) == nil);
        NSDictionary *bad = @{@"timestamp": @1799999820000LL, @"value": @1};
        assert(PicniqueRingCountPayload(bad, received) == nil);
    }
    return 0;
}
