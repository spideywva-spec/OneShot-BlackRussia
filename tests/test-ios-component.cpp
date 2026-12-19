#include "../IOS/OneShotIOS.h"

#include <cassert>
#include <cstdio>

int main() {
    assert(oneshot_ios_api_version() == 0x01070000u);
    assert(oneshot_ios_init() == 1);
    assert(oneshot_ios_set_feature(ONESHOT_FEATURE_WORLD_TO_SCREEN, 1) == 1);

    OneShotMatrix4 identity{};
    identity.m[0] = 1.0f;
    identity.m[5] = 1.0f;
    identity.m[10] = 1.0f;
    identity.m[15] = 1.0f;

    OneShotVec3 screen{};
    assert(oneshot_ios_world_to_screen(&identity, {0.0f, 0.0f, 0.0f},
                                      1920.0f, 1080.0f, &screen));
    assert(screen.x == 960.0f);
    assert(screen.y == 540.0f);

    oneshot_ios_shutdown();
    assert(oneshot_ios_world_to_screen(&identity, {0.0f, 0.0f, 0.0f},
                                      1920.0f, 1080.0f, &screen) == 0);
    std::puts("OneShotIOS component tests passed");
    return 0;
}
