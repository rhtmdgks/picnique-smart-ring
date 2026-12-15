#pragma once
#if DEBUG
#import <Foundation/Foundation.h>

// Return fixed labels only. Never interpolate dataValue, peer names or IDs.
static inline NSString *PicniqueTouchTrace(id payload) {
    if (![payload isKindOfClass:NSDictionary.class]) return @"TOUCH_EVENT INVALID";
    id key = payload[@"keyType"];
    id type = payload[@"touchType"];
    if (![key isKindOfClass:NSNumber.class]) return @"TOUCH_EVENT INVALID";
    if (![key isEqualToNumber:@1]) return @"TOUCH_EVENT OTHER_KEY";
    if (![type isKindOfClass:NSNumber.class]) return @"TOUCH_EVENT INVALID";
    if ([type isEqualToNumber:@1]) return @"TOUCH_EVENT keyType=1 touchType=1 SINGLE_TAP";
    if ([type isEqualToNumber:@5]) return @"TOUCH_EVENT keyType=1 touchType=5 SHAKE";
    return @"TOUCH_EVENT keyType=1 OTHER_TOUCH";
}

static inline NSString *PicniqueFlagTrace(NSNumber *decoded) {
    if (!decoded) return @"COUNT_FLAG FIELD_UNKNOWN RAW_PRESENCE UNKNOWN";
    return decoded.boolValue ? @"COUNT_FLAG decoded=true RAW_PRESENCE UNKNOWN"
                             : @"COUNT_FLAG decoded=false RAW_PRESENCE UNKNOWN";
}

static inline NSString *PicniqueFirmwareTrace(NSString *model, NSString *version) {
    NSString *label = @"UNKNOWN";
    if ([model isKindOfClass:NSString.class]) {
        NSString *value = [model stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].uppercaseString;
        if ([@[@"SY17B", @"SY-17B", @"SY17-B", @"SY-17-B"] containsObject:value]) label = @"SY17B";
        if ([@[@"SY17A", @"SY-17A", @"SY17-A", @"SY-17-A"] containsObject:value]) label = @"SY17A";
    }
    BOOL valid = [version isKindOfClass:NSString.class] && version.length <= 11 &&
        [version rangeOfString:@"\\A[0-9]{1,3}[.][0-9]{1,3}[.][0-9]{1,3}\\z"
                       options:NSRegularExpressionSearch].location != NSNotFound;
    return [NSString stringWithFormat:@"MODEL=%@ FW=%@", label, valid ? version : @"UNKNOWN"];
}

static inline BOOL PicniqueTraceBlocks(NSString *method) {
    return [@[@"getCountControl", @"setCountControl", @"controlSensorRaw", @"ringOta"]
            containsObject:method];
}
#endif
