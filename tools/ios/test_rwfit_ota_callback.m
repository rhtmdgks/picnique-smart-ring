// clang -fobjc-arc -framework Foundation tools/ios/test_rwfit_ota_callback.m -o /tmp/test-rwfit-ota && /tmp/test-rwfit-ota
#import "../../third_party/rwfit_ble/ios/rwfit_ble/Sources/rwfit_ble/PicniqueOtaTerminal.h"
#include <assert.h>
int main(void) {
    @autoreleasepool {
        assert(PicniqueOtaFinishPayload(0, nil) == nil);
        assert(PicniqueOtaFinishPayload(0, @1) == nil);
        assert(PicniqueOtaFinishPayload(0, @"100%") == nil);
        assert(PicniqueOtaFinishPayload(0, @"finished") == nil);
        assert([PicniqueOtaFinishPayload(0, @"Finished") isEqualToDictionary:@{}]);
        assert([PicniqueOtaFinishPayload(-1, @"Finished") isEqualToDictionary:@{@"code": @(-1)}]);
        assert([PicniqueOtaFinishPayload(1, nil) isEqualToDictionary:@{@"code": @(1)}]);
    }
    return 0;
}
