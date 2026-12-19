#include "OneShotIOS.h"

#include <atomic>
#include <cmath>
#include <cstdio>
#include <mutex>

#if defined(__APPLE__)
#include <TargetConditionals.h>
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#endif

namespace {
std::atomic<int> g_initialized{0};
std::atomic<uint32_t> g_features{0};
std::mutex g_state_mutex;

bool world_to_screen(const OneShotMatrix4 &matrix,
                     OneShotVec3 world,
                     float viewport_width,
                     float viewport_height,
                     OneShotVec3 &screen) {
    if (!std::isfinite(viewport_width) || !std::isfinite(viewport_height) ||
        viewport_width <= 0.0f || viewport_height <= 0.0f ||
        !std::isfinite(world.x) || !std::isfinite(world.y) ||
        !std::isfinite(world.z)) {
        return false;
    }
    for (const float value : matrix.m) {
        if (!std::isfinite(value)) {
            return false;
        }
    }

    const float x = matrix.m[0] * world.x + matrix.m[4] * world.y +
                    matrix.m[8] * world.z + matrix.m[12];
    const float y = matrix.m[1] * world.x + matrix.m[5] * world.y +
                    matrix.m[9] * world.z + matrix.m[13];
    const float z = matrix.m[2] * world.x + matrix.m[6] * world.y +
                    matrix.m[10] * world.z + matrix.m[14];
    const float w = matrix.m[3] * world.x + matrix.m[7] * world.y +
                    matrix.m[11] * world.z + matrix.m[15];

    if (!std::isfinite(w) || std::fabs(w) < 1e-7f) {
        return false;
    }

    const float ndc_x = x / w;
    const float ndc_y = y / w;
    screen.x = (ndc_x * 0.5f + 0.5f) * viewport_width;
    screen.y = (0.5f - ndc_y * 0.5f) * viewport_height;
    screen.z = z / w;
    return ndc_x >= -1.0f && ndc_x <= 1.0f &&
           ndc_y >= -1.0f && ndc_y <= 1.0f;
}
}

extern "C" int oneshot_ios_init(void) {
    std::lock_guard<std::mutex> lock(g_state_mutex);
    g_initialized.store(1);
    return 1;
}

extern "C" void oneshot_ios_shutdown(void) {
    std::lock_guard<std::mutex> lock(g_state_mutex);
    g_features.store(0);
    g_initialized.store(0);
}

extern "C" int oneshot_ios_set_feature(OneShotFeature feature, int enabled) {
    if (feature <= ONESHOT_FEATURE_NONE || feature > ONESHOT_FEATURE_NETWORK_OBSERVER) {
        return 0;
    }
    if (!g_initialized.load()) {
        return 0;
    }
    const uint32_t bit = 1u << static_cast<uint32_t>(feature);
    if (enabled) {
        g_features.fetch_or(bit);
    } else {
        g_features.fetch_and(~bit);
    }
    return 1;
}

extern "C" int oneshot_ios_world_to_screen(const OneShotMatrix4 *projection_view,
                                           OneShotVec3 world,
                                           float viewport_width,
                                           float viewport_height,
                                           OneShotVec3 *screen) {
    if (!g_initialized.load() || !projection_view || !screen) {
        return 0;
    }
    if (!(g_features.load() & (1u << ONESHOT_FEATURE_WORLD_TO_SCREEN))) {
        return 0;
    }
    return world_to_screen(*projection_view, world, viewport_width,
                           viewport_height, *screen) ? 1 : 0;
}

extern "C" OneShotImageInfo oneshot_ios_main_image_info(void) {
    OneShotImageInfo result{};
#if defined(__APPLE__)
    const char *name = _dyld_get_image_name(0);
    if (name) {
        std::snprintf(result.name, sizeof(result.name), "%s", name);
    }
    const mach_header_64 *header =
        reinterpret_cast<const mach_header_64 *>(_dyld_get_image_header(0));
    if (header) {
        result.image_address =
            reinterpret_cast<uintptr_t>(header) + _dyld_get_image_vmaddr_slide(0);
        const uint8_t *cursor = reinterpret_cast<const uint8_t *>(header) +
                                sizeof(mach_header_64);
        for (uint32_t index = 0; index < header->ncmds; ++index) {
            const load_command *command =
                reinterpret_cast<const load_command *>(cursor);
            if (command->cmd == LC_SEGMENT_64) {
                const segment_command_64 *segment =
                    reinterpret_cast<const segment_command_64 *>(cursor);
                result.image_size += static_cast<uint64_t>(segment->vmsize);
                if (segment->segname[0] == '_' && segment->segname[1] == '_' &&
                    segment->segname[2] == 'T' && segment->segname[3] == 'E' &&
                    segment->segname[4] == 'X' && segment->segname[5] == 'T') {
                    result.text_address =
                        segment->vmaddr + _dyld_get_image_vmaddr_slide(0);
                    result.text_size = static_cast<uint64_t>(segment->vmsize);
                }
            }
            cursor += command->cmdsize;
        }
    }
#endif
    return result;
}

extern "C" uint32_t oneshot_ios_api_version(void) {
    return 0x01070000u;
}

#if defined(__APPLE__) && TARGET_OS_IOS
extern "C" void oneshot_ios_show_floating_menu(void);
__attribute__((constructor))
static void oneshot_ios_framework_init(void) {
    oneshot_ios_init();
    oneshot_ios_show_floating_menu();
}
#endif
