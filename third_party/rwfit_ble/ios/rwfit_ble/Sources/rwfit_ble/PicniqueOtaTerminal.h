// Mirrors the terminal contract in RWFit native SDK e7b78e8, FirmwareUpgradeController.m.
// The native callback's progress is deliberately NOT an input to completion.
#import <Foundation/Foundation.h>

// rwfit_ble 0.0.10 treats a code field in an otaFinish event as an error.
// nil means continue reporting progress. An empty dictionary means success.
static inline NSDictionary *PicniqueOtaFinishPayload(int code, id data) {
    if (code != 0) return @{@"code": @(code)};
    if ([data isKindOfClass:NSString.class] && [data isEqualToString:@"Finished"]) return @{};
    return nil;
}
