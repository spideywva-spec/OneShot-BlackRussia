#pragma once

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define ONESHOT_DEBUG_MAX_ENTITIES 64
#define ONESHOT_DEBUG_MAX_COMMANDS 256
#define ONESHOT_DEBUG_LABEL_CAPACITY 48

typedef struct {
    float x;
    float y;
    float z;
} OneShotDebugVec3;

typedef struct {
    float x;
    float y;
    float width;
    float height;
} OneShotDebugRect;

typedef struct {
    uint32_t id;
    OneShotDebugVec3 world_position;
    float world_height;
    uint32_t rgba;
    char label[ONESHOT_DEBUG_LABEL_CAPACITY];
} OneShotDebugEntity;

typedef enum {
    ONESHOT_DEBUG_COMMAND_LINE = 1,
    ONESHOT_DEBUG_COMMAND_RECT = 2,
    ONESHOT_DEBUG_COMMAND_LABEL = 3
} OneShotDebugCommandType;

typedef struct {
    OneShotDebugCommandType type;
    float x1;
    float y1;
    float x2;
    float y2;
    uint32_t rgba;
    uint32_t entity_id;
    char text[ONESHOT_DEBUG_LABEL_CAPACITY];
} OneShotDebugCommand;

typedef struct {
    int boxes_enabled;
    int lines_enabled;
    int labels_enabled;
    float box_width;
    float box_height;
    uint32_t default_rgba;
} OneShotDebugOverlayConfig;

/* Offline-only API: callers explicitly provide local/test entities. No game
   memory scanning, networking, hooks, or remote-player discovery is performed. */
void oneshot_debug_overlay_default_config(OneShotDebugOverlayConfig *config);
int oneshot_debug_overlay_build(const OneShotDebugEntity *entities,
                                uint32_t entity_count,
                                const float *projection_view_column_major_4x4,
                                float viewport_width,
                                float viewport_height,
                                const OneShotDebugOverlayConfig *config,
                                OneShotDebugCommand *commands,
                                uint32_t command_capacity);
uint32_t oneshot_debug_overlay_api_version(void);

#ifdef __cplusplus
}
#endif
