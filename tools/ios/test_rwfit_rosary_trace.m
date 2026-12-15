#import "../../third_party/rwfit_ble/ios/rwfit_ble/Sources/rwfit_ble/PicniqueRosaryTrace.h"
#include <assert.h>

int main(void) {
    @autoreleasepool {
        assert([PicniqueTouchTrace((@{@"keyType": @1, @"touchType": @1})) hasSuffix:@" SINGLE_TAP"]);
        assert([PicniqueTouchTrace((@{@"keyType": @1, @"touchType": @5})) hasSuffix:@" SHAKE"]);
        assert([PicniqueTouchTrace((@{@"keyType": @4, @"touchType": @1})) hasSuffix:@" OTHER_KEY"]);
        assert([PicniqueTouchTrace((@{@"keyType": @2, @"touchType": @5})) hasSuffix:@" OTHER_KEY"]);
        assert([PicniqueTouchTrace((@{@"keyType": @1, @"touchType": @6})) hasSuffix:@" OTHER_TOUCH"]);
        assert([PicniqueTouchTrace(@{}) hasSuffix:@" INVALID"]);
        assert([PicniqueTouchTrace(nil) hasSuffix:@" INVALID"]);
        assert([PicniqueFlagTrace(nil) containsString:@"FIELD_UNKNOWN"]);
        assert([PicniqueFlagTrace(@NO) containsString:@"decoded=false"]);
        assert([PicniqueFlagTrace(@YES) containsString:@"decoded=true"]);
        assert([PicniqueFlagTrace(@YES) hasSuffix:@"RAW_PRESENCE UNKNOWN"]);
        assert([PicniqueFirmwareTrace(@"sy-17-b", @"1.2.3") isEqual:@"MODEL=SY17B FW=1.2.3"]);
        assert([PicniqueFirmwareTrace(@"SY17A", nil) isEqual:@"MODEL=SY17A FW=UNKNOWN"]);
        assert([PicniqueFirmwareTrace(@"SY17B-private", @"1.2.3-private") isEqual:@"MODEL=UNKNOWN FW=UNKNOWN"]);
        for (NSString *name in @[@"getCountControl", @"setCountControl", @"controlSensorRaw", @"ringOta"]) {
            assert(PicniqueTraceBlocks(name));
        }
        assert(!PicniqueTraceBlocks(@"getFirmwareVersion"));
        assert(!PicniqueTraceBlocks(@"getPower"));
    }
    return 0;
}
