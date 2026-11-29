// clang -fobjc-arc -framework Foundation tools/ios/test_rwfit_ota_callback.m -o /tmp/test-rwfit-ota && /tmp/test-rwfit-ota
#import "../../third_party/rwfit_ble/ios/rwfit_ble/Sources/rwfit_ble/PicniqueOtaTerminal.h"
#include <assert.h>
int main(void) {
    @autoreleasepool {
        assert(PicniqueClassifyOtaCallback(0, nil) == PicniqueOtaPending);
        assert(PicniqueClassifyOtaCallback(0, @1) == PicniqueOtaPending);
        assert(PicniqueClassifyOtaCallback(0, @"100%") == PicniqueOtaPending);
        assert(PicniqueClassifyOtaCallback(0, @"finished") == PicniqueOtaPending);
        assert(PicniqueClassifyOtaCallback(0, @"Finished") == PicniqueOtaDidFinish);
        assert(PicniqueClassifyOtaCallback(-1, @"Finished") == PicniqueOtaFailed);
        assert(PicniqueClassifyOtaCallback(1, nil) == PicniqueOtaFailed);
    }
    return 0;
}
