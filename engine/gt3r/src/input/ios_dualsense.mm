#import <Foundation/Foundation.h>
#import <GameController/GameController.h>

#include <cstdint>

static void applyEffect(
    GCDualSenseAdaptiveTrigger *trigger,
    const uint8_t *effect
) {
    switch (effect[0]) {
        case 0x01:
            [trigger setModeFeedbackWithStartPosition:effect[1] / 255.0f
                                  resistiveStrength:effect[2] / 255.0f];
            break;

        case 0x06:
            // Approximate conversion; needs testing on a physical controller.
            [trigger setModeVibrationWithStartPosition:effect[3] / 255.0f
                                           amplitude:effect[2] / 63.0f
                                           frequency:effect[1] / 255.0f];
            break;

        default:
            [trigger setModeOff];
            break;
    }
}

extern "C" bool gt4r_ios_send_dualsense(
    const uint8_t *left,
    const uint8_t *right
) {
    @autoreleasepool {
        if (@available(iOS 14.5, *)) {
            NSArray<GCController *> *controllers = GCController.controllers;

            // Do not guess which controller belongs to the player.
            if (controllers.count != 1) return false;

            GCExtendedGamepad *gamepad = controllers.firstObject.extendedGamepad;
            if (![gamepad isKindOfClass:GCDualSenseGamepad.class]) return false;

            GCDualSenseGamepad *dualsense = (GCDualSenseGamepad *)gamepad;
            applyEffect(dualsense.leftTrigger, left);
            applyEffect(dualsense.rightTrigger, right);
            return true;
        }
        return false;
    }
}
