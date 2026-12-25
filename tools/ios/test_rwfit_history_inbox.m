#import "../../third_party/rwfit_ble/ios/rwfit_ble/Sources/rwfit_ble/PicniqueHistoryInbox.h"
#include <assert.h>

int main(void) {
    @autoreleasepool {
        NSDictionary *row = @{@"batchId": @"a", @"sourceRing": @"fixture",
                              @"type": @"bo", @"data": @[], @"createdAt": @100};
        assert(PicniqueInboxLive(row, 172900));
        assert(!PicniqueInboxLive(row, 172901));
        assert(!PicniqueInboxLive(@{}, 100));
        assert(!PicniqueInboxLive(NSNull.null, 100));
        assert(!PicniqueInboxCanStart(nil));
        assert(PicniqueInboxCanStart(@[]));
        NSMutableArray *rows = [NSMutableArray array];
        for (int i = 0; i < 63; i++) [rows addObject:row];
        assert(PicniqueInboxCanStart(rows));
        [rows addObject:row];
        assert(!PicniqueInboxCanStart(rows));
        assert(!PicniqueInboxCanStart(@[NSDate.date]));
        NSString *large = [@"x" stringByPaddingToLength:1536*1024 withString:@"x" startingAtIndex:0];
        assert(!PicniqueInboxCanStart(@[large]));
    }
    return 0;
}
