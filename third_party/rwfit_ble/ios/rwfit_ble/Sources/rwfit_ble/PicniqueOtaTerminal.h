// Mirrors the terminal contract in RWFit native SDK e7b78e8, FirmwareUpgradeController.m.
// The native callback's progress is deliberately NOT an input to completion.
#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, PicniqueOtaTerminal) {
    PicniqueOtaPending,
    PicniqueOtaDidFinish,
    PicniqueOtaFailed,
};

static inline PicniqueOtaTerminal PicniqueClassifyOtaCallback(int code, id data) {
    if (code != 0) return PicniqueOtaFailed;
    return [data isKindOfClass:NSString.class] && [data isEqualToString:@"Finished"]
        ? PicniqueOtaDidFinish : PicniqueOtaPending;
}
