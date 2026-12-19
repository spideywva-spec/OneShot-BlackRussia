#pragma once

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    float x;
    float y;
    float z;
} OneShotVec3;

typedef struct {
    float m[16];
} OneShotMatrix4;

typedef struct {
    uint64_t image_address;
    uint64_t image_size;
    uint64_t text_address;
    uint64_t text_size;
    char name[256];
} OneShotImageInfo;

typedef enum {
    ONESHOT_FEATURE_NONE = 0,
    ONESHOT_FEATURE_OVERLAY = 1,
    ONESHOT_FEATURE_WORLD_TO_SCREEN = 2,
    ONESHOT_FEATURE_NETWORK_OBSERVER = 3
} OneShotFeature;

int oneshot_ios_init(void);
void oneshot_ios_shutdown(void);
int oneshot_ios_set_feature(OneShotFeature feature, int enabled);
int oneshot_ios_world_to_screen(const OneShotMatrix4 *projection_view,
                                OneShotVec3 world,
                                float viewport_width,
                                float viewport_height,
                                OneShotVec3 *screen);
OneShotImageInfo oneshot_ios_main_image_info(void);
uint32_t oneshot_ios_api_version(void);

#ifdef __cplusplus
}
#endif
