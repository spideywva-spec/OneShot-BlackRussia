#include "../IOS/OfflineDebugOverlay.h"

#include <cassert>
#include <cstring>
#include <cstdio>

int main() {
    OneShotDebugOverlayConfig config{};
    oneshot_debug_overlay_default_config(&config);
    assert(config.boxes_enabled == 1 && config.labels_enabled == 1);
    assert(oneshot_debug_overlay_api_version() == 0x01000000u);

    float identity[16]{};
    identity[0] = identity[5] = identity[10] = identity[15] = 1.0f;
    OneShotDebugEntity entity{};
    entity.id = 7;
    entity.world_position = {0.0f, 0.0f, 0.0f};
    std::strncpy(entity.label, "Offline test dummy", sizeof(entity.label) - 1);

    OneShotDebugCommand commands[8]{};
    int count = oneshot_debug_overlay_build(&entity, 1, identity, 200.0f, 100.0f,
                                            &config, commands, 8);
    assert(count == 2);
    assert(commands[0].type == ONESHOT_DEBUG_COMMAND_RECT);
    assert(commands[0].entity_id == 7);
    assert(commands[1].type == ONESHOT_DEBUG_COMMAND_LABEL);
    assert(std::strcmp(commands[1].text, "Offline test dummy") == 0);

    config.lines_enabled = 1;
    count = oneshot_debug_overlay_build(&entity, 1, identity, 200.0f, 100.0f,
                                        &config, commands, 8);
    assert(count == 3 && commands[1].type == ONESHOT_DEBUG_COMMAND_LINE);

    assert(oneshot_debug_overlay_build(&entity, 1, identity, 0.0f, 100.0f,
                                       &config, commands, 8) == -1);
    float behind[16]{};
    behind[0] = behind[5] = behind[10] = 1.0f;
    behind[15] = -1.0f;
    assert(oneshot_debug_overlay_build(&entity, 1, behind, 200.0f, 100.0f,
                                       &config, commands, 8) == 0);
    assert(oneshot_debug_overlay_build(&entity, ONESHOT_DEBUG_MAX_ENTITIES + 1,
                                       identity, 200.0f, 100.0f, &config,
                                       commands, 8) == -1);
    std::puts("Offline debug overlay tests passed");
    return 0;
}
