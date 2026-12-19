#include "OneShotOverlay.h"
#include <cmath>

extern "C" int oneshot_ios_overlay_project_entity(
    const OneShotMatrix4 *projection_view,
    const OneShotOverlayEntity *entity,
    float viewport_width,
    float viewport_height,
    OneShotOverlayPrimitive *output) {
    if (!projection_view || !entity || !output ||
        !std::isfinite(viewport_width) || !std::isfinite(viewport_height) ||
        viewport_width <= 0.0f || viewport_height <= 0.0f) return 0;

    OneShotVec3 feet{}, head{};
    const int feet_ok = oneshot_ios_world_to_screen(projection_view,
        entity->feet_world, viewport_width, viewport_height, &feet);
    const int head_ok = oneshot_ios_world_to_screen(projection_view,
        entity->head_world, viewport_width, viewport_height, &head);
    if (!feet_ok || !head_ok || head.y >= feet.y) {
        output->visible = 0;
        output->player_id = entity->player_id;
        return 0;
    }

    const float height = feet.y - head.y;
    const float width = height * 0.42f;
    output->left = head.x - width * 0.5f;
    output->right = head.x + width * 0.5f;
    output->top = head.y;
    output->bottom = feet.y;
    output->line_start_x = viewport_width * 0.5f;
    output->line_start_y = 0.0f;
    output->line_end_x = head.x;
    output->line_end_y = head.y;
    output->player_id = entity->player_id;
    output->visible = 1;
    return 1;
}
