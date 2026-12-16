#import <Foundation/Foundation.h>

// Retain the existing 48-hour replay policy even while a process stays alive.
static inline BOOL PicniqueInboxLive(id row, NSTimeInterval now) {
    return [row isKindOfClass:NSDictionary.class] &&
           [row[@"batchId"] isKindOfClass:NSString.class] && [row[@"batchId"] length] &&
           [row[@"sourceRing"] isKindOfClass:NSString.class] && [row[@"sourceRing"] length] &&
           [row[@"type"] isKindOfClass:NSString.class] &&
           [row[@"data"] isKindOfClass:NSArray.class] &&
           [row[@"createdAt"] isKindOfClass:NSNumber.class] &&
           now - [row[@"createdAt"] doubleValue] <= 172800;
}

// Reserve room for additional categories before a potentially destructive
// all-history read. The disk write itself remains the final availability test.
static inline BOOL PicniqueInboxCanStart(NSArray *rows) {
    if (!rows || rows.count >= 64 || ![NSJSONSerialization isValidJSONObject:rows]) return NO;
    NSData *encoded = [NSJSONSerialization dataWithJSONObject:rows options:0 error:nil];
    return encoded && encoded.length < 1536 * 1024;
}
