// MIT License
// Copyright (c) 2021-2026 LinearMouse

#import "GestureKitHID.h"
#import <Foundation/Foundation.h>
#import <dlfcn.h>

@interface GKDHIDEvent : NSObject
- (instancetype)initWithType:(uint32_t)type timestamp:(uint64_t)time senderID:(uint64_t)sender;
@property uint32_t options;
@property (readonly) uint32_t type;
@property (readonly) NSArray<GKDHIDEvent *> *children;
- (void)setIntegerValue:(NSInteger)value forField:(uint32_t)field;
- (NSInteger)integerValueForField:(uint32_t)field;
- (void)setDoubleValue:(double)value forField:(uint32_t)field;
- (double)doubleValueForField:(uint32_t)field;
- (void)appendEvent:(GKDHIDEvent *)child;
@end

static void *sky(const char *name) {
    static void *library;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY | RTLD_LOCAL);
    });
    return library ? dlsym(library, name) : NULL;
}

enum {
    swipe = 23, speed = 9, motion = (swipe << 16) + 1, progressField = (swipe << 16) + 2,
    flavor = (swipe << 16) + 5, speedX = speed << 16, speedY = speedX + 1
};

CGEventRef GKDCreateDockSwipe(uint32_t axis, uint32_t phase, double progress, double velocity) {
    static Class eventClass;
    static void (*attach)(CGEventRef, CFTypeRef);
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        attach = sky("SLEventSetIOHIDEvent");
        Class cls = NSClassFromString(@"HIDEvent");
        if (attach && [cls instancesRespondToSelector:@selector(initWithType:timestamp:senderID:)] &&
            [cls instancesRespondToSelector:@selector(setOptions:)] &&
            [cls instancesRespondToSelector:@selector(options)] &&
            [cls instancesRespondToSelector:@selector(type)] &&
            [cls instancesRespondToSelector:@selector(children)] &&
            [cls instancesRespondToSelector:@selector(setIntegerValue:forField:)] &&
            [cls instancesRespondToSelector:@selector(integerValueForField:)] &&
            [cls instancesRespondToSelector:@selector(setDoubleValue:forField:)] &&
            [cls instancesRespondToSelector:@selector(doubleValueForField:)] &&
            [cls instancesRespondToSelector:@selector(appendEvent:)]) {
            eventClass = cls;
        }
    });
    if (!eventClass) return NULL;
    GKDHIDEvent *hid = [(GKDHIDEvent *)[eventClass alloc] initWithType:swipe timestamp:0 senderID:0];
    if (!hid) return NULL;
    hid.options = phase << 24;
    [hid setIntegerValue:axis forField:motion];
    [hid setIntegerValue:3 forField:flavor];
    [hid setDoubleValue:progress forField:progressField];
    if (phase == 4 || phase == 8) {
        GKDHIDEvent *child = [(GKDHIDEvent *)[eventClass alloc] initWithType:speed timestamp:0 senderID:0];
        if (!child) return NULL;
        [child setDoubleValue:velocity forField:(axis == 2 ? speedY : speedX)];
        [hid appendEvent:child];
    }
    CGEventRef event = CGEventCreate(NULL);
    if (event) {
        CGEventSetType(event, 30);
        attach(event, (__bridge CFTypeRef)hid);
    }
    return event;
}

bool GKDInspectDockSwipe(CGEventRef event, uint32_t *axis, uint32_t *phase, double *progress, double *velocity) {
    CFTypeRef (*copy)(CGEventRef) = sky("CGEventCopyIOHIDEvent");
    if (!copy || CGEventGetType(event) != 30) return false;
    GKDHIDEvent *hid = CFBridgingRelease(copy(event));
    if (!hid) return false;
    bool valid = hid.type == swipe && [hid integerValueForField:flavor] == 3;
    if (valid) {
        *axis = (uint32_t)[hid integerValueForField:motion];
        *phase = (hid.options >> 24) & 15;
        *progress = [hid doubleValueForField:progressField];
        *velocity = [hid.children.firstObject doubleValueForField:(*axis == 2 ? speedY : speedX)];
        valid = *phase < 4 || hid.children.firstObject.type == speed;
    }
    return valid;
}

int GKDManagedSpaceCount(void) {
    int (*mainID)(void) = sky("CGSMainConnectionID");
    uint64_t (*active)(int) = sky("CGSGetActiveSpace");
    CFArrayRef (*displays)(int) = sky("CGSCopyManagedDisplaySpaces");
    if (!mainID || !active || !displays) return 0;
    int connection = mainID();
    uint64_t space = active(connection);
    NSArray *layout = CFBridgingRelease(displays(connection));
    int count = 0;
    for (NSDictionary *display in layout) {
        if ([display[@"Current Space"][@"ManagedSpaceID"] unsignedLongLongValue] == space) {
            count = (int)[display[@"Spaces"] count];
            break;
        }
    }
    return count;
}
