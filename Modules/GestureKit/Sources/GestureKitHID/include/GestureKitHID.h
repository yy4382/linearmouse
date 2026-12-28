// MIT License
// Copyright (c) 2021-2026 LinearMouse

#import <CoreGraphics/CoreGraphics.h>

CGEventRef _Nullable GKDCreateDockSwipe(uint32_t axis, uint32_t phase, double progress, double velocity) CF_RETURNS_RETAINED;
bool GKDInspectDockSwipe(CGEventRef _Nonnull event, uint32_t *_Nonnull axis, uint32_t *_Nonnull phase,
                        double *_Nonnull progress, double *_Nonnull velocity);
int GKDManagedSpaceCount(void);
