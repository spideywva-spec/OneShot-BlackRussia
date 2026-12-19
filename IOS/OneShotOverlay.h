#pragma once
#include "OneShotIOS.h"
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    OneShotVec3 feet_world;
    OneShotVec3 head_world;
    uint32_t player_id;
} OneShotOverlayEntity;

typedef struct {
    float left, top, right, bottom;
    float line_start_x, line_start_y, line_end_x, line_end_y;
    uint32_t player_id;
    int visible;
} OneShotOverlayPrimitive;

// Pure layout adapter: accepts externally supplied game entity coordinates.
// It does not inspect or modify BrBase memory and does not install hooks.
int oneshot_ios_overlay_project_entity(const OneShotMatrix4 *projection_view,
                                       const OneShotOverlayEntity *entity,
                                       float viewport_width,
                                       float viewport_height,
                                       OneShotOverlayPrimitive *output);

#ifdef __cplusplus
}
#endif
