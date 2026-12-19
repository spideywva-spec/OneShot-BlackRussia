#include "../IOS/OneShotIOS.h"
#include "../IOS/OneShotOverlay.h"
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
    identity.m[0] = identity.m[5] = identity.m[10] = identity.m[15] = 1.0f;
    OneShotVec3 screen{};
    assert(oneshot_ios_world_to_screen(&identity, {0,0,0}, 1920,1080,&screen) == 1);
    assert(screen.x == 960 && screen.y == 540);
    assert(oneshot_ios_world_to_screen(&identity, {0,0,0}, 0,1080,&screen) == 0);
    OneShotMatrix4 zero_w{};
    assert(oneshot_ios_world_to_screen(&zero_w, {0,0,0}, 1920,1080,&screen) == 0);
    assert(oneshot_ios_world_to_screen(&identity, {NAN,0,0}, 1920,1080,&screen) == 0);
    assert(oneshot_ios_world_to_screen(&identity, {0,0,0}, INFINITY,1080,&screen) == 0);
    OneShotVec3 outside{};
    assert(oneshot_ios_world_to_screen(&identity, {2,0,0}, 1920,1080,&outside) == 0);
    assert(outside.x > 1920);

    OneShotOverlayEntity entity{{0,-0.5f,0},{0,0.5f,0},42};
    OneShotOverlayPrimitive primitive{};
    assert(oneshot_ios_overlay_project_entity(&identity,&entity,1920,1080,&primitive) == 1);\n    assert(primitive.visible == 1 && primitive.player_id == 42);\n    assert(primitive.top == 270 && primitive.bottom == 810);\n    assert(primitive.left < primitive.right);\n    assert(primitive.line_start_x == 960 && primitive.line_end_x == 960);
    oneshot_ios_shutdown();
    assert(oneshot_ios_world_to_screen(&identity,{0,0,0},1920,1080,&screen) == 0);
    std::puts("OneShotIOS component tests passed");
}
