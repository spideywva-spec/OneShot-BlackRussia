#include "../IOS/OneShotIOS.h"

#include <cassert>
#include <cmath>
#include <cstdio>

int main() {
    assert(oneshot_ios_api_version() == 0x01070000u);
    oneshot_ios_shutdown();
    assert(oneshot_ios_set_feature(ONESHOT_FEATURE_WORLD_TO_SCREEN, 1) == 0);
    assert(oneshot_ios_init() == 1);
    assert(oneshot_ios_set_feature(static_cast<OneShotFeature>(99), 1) == 0);
    assert(oneshot_ios_set_feature(ONESHOT_FEATURE_WORLD_TO_SCREEN, 1) == 1);

    OneShotMatrix4 identity{};
    identity.m[0] = 1.0f;
    identity.m[5] = 1.0f;
    identity.m[10] = 1.0f;
    identity.m[15] = 1.0f;

    OneShotVec3 screen{};
    assert(oneshot_ios_world_to_screen(&identity, {0.0f, 0.0f, 0.0f},
                                      1920.0f, 1080.0f, &screen) == 1);
    assert(screen.x == 960.0f);
    assert(screen.y == 540.0f);
    assert(oneshot_ios_world_to_screen(&identity, {0.0f, 0.0f, 0.0f},
                                      0.0f, 1080.0f, &screen) == 0);

    OneShotMatrix4 zero_w{};
    assert(oneshot_ios_world_to_screen(&zero_w, {0.0f, 0.0f, 0.0f},
                                      1920.0f, 1080.0f, &screen) == 0);

    assert(oneshot_ios_world_to_screen(&identity, {NAN, 0.0f, 0.0f},
                                       1920.0f, 1080.0f, &screen) == 0);
    assert(oneshot_ios_world_to_screen(&identity, {0.0f, 0.0f, 0.0f},
                                       INFINITY, 1080.0f, &screen) == 0);

    OneShotVec3 outside{};
    assert(oneshot_ios_world_to_screen(&identity, {2.0f, 0.0f, 0.0f},
                                       1920.0f, 1080.0f, &outside) == 0);
    assert(outside.x > 1920.0f);

    oneshot_ios_shutdown();
    assert(oneshot_ios_world_to_screen(&identity, {0.0f, 0.0f, 0.0f},
                                      1920.0f, 1080.0f, &screen) == 0);
    std::puts("OneShotIOS component tests passed");
    return 0;
}
