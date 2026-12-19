#include "OfflineDebugOverlay.h"

#include <cmath>
#include <cstring>

namespace {
bool project(const float *m, const OneShotDebugVec3 &p,
             float width, float height, float &sx, float &sy) {
    if (!m || !std::isfinite(p.x) || !std::isfinite(p.y) ||
        !std::isfinite(p.z) || !std::isfinite(width) ||
        !std::isfinite(height) || width <= 0.0f || height <= 0.0f) {
        return false;
    }
    for (int i = 0; i < 16; ++i) {
        if (!std::isfinite(m[i])) return false;
    }
    const float x = m[0]*p.x + m[4]*p.y + m[8]*p.z + m[12];
    const float y = m[1]*p.x + m[5]*p.y + m[9]*p.z + m[13];
    const float w = m[3]*p.x + m[7]*p.y + m[11]*p.z + m[15];
    if (!std::isfinite(w) || w <= 1.0e-6f) return false;
    const float nx = x / w;
    const float ny = y / w;
    if (!std::isfinite(nx) || !std::isfinite(ny) ||
        nx < -1.0f || nx > 1.0f || ny < -1.0f || ny > 1.0f) return false;
    sx = (nx * 0.5f + 0.5f) * width;
    sy = (0.5f - ny * 0.5f) * height;
    return std::isfinite(sx) && std::isfinite(sy);
}

void append(OneShotDebugCommand *out, uint32_t cap, int &count,
            OneShotDebugCommandType type, float x1, float y1,
            float x2, float y2, uint32_t rgba, uint32_t id,
            const char *label = nullptr) {
    if (count >= static_cast<int>(cap)) return;
    OneShotDebugCommand &c = out[count++];
    c = {};
    c.type = type;
    c.x1 = x1; c.y1 = y1; c.x2 = x2; c.y2 = y2;
    c.rgba = rgba;
    c.entity_id = id;
    if (label) {
        std::strncpy(c.text, label, ONESHOT_DEBUG_LABEL_CAPACITY - 1);
        c.text[ONESHOT_DEBUG_LABEL_CAPACITY - 1] = '\0';
    }
}
}

extern "C" void oneshot_debug_overlay_default_config(OneShotDebugOverlayConfig *c) {
    if (!c) return;
    c->boxes_enabled = 1;
    c->lines_enabled = 0;
    c->labels_enabled = 1;
    c->box_width = 48.0f;
    c->box_height = 96.0f;
    c->default_rgba = 0xFF40D080u;
}

extern "C" int oneshot_debug_overlay_build(
    const OneShotDebugEntity *entities, uint32_t entity_count,
    const float *matrix, float viewport_width, float viewport_height,
    const OneShotDebugOverlayConfig *config,
    OneShotDebugCommand *commands, uint32_t capacity) {
    if (!entities || !matrix || !config || !commands || capacity == 0 ||
        entity_count > ONESHOT_DEBUG_MAX_ENTITIES ||
        !std::isfinite(viewport_width) || !std::isfinite(viewport_height) ||
        viewport_width <= 0.0f || viewport_height <= 0.0f ||
        !std::isfinite(config->box_width) || !std::isfinite(config->box_height) ||
        config->box_width <= 0.0f || config->box_height <= 0.0f) return -1;

    int count = 0;
    const float center_x = viewport_width * 0.5f;
    const float bottom_y = viewport_height;
    for (uint32_t i = 0; i < entity_count && count < static_cast<int>(capacity); ++i) {
        const OneShotDebugEntity &e = entities[i];
        float x = 0.0f, y = 0.0f;
        if (!project(matrix, e.world_position, viewport_width, viewport_height, x, y))
            continue;
        const uint32_t color = e.rgba ? e.rgba : config->default_rgba;
        const float half = config->box_width * 0.5f;
        const float top = y - config->box_height;
        const float left = x - half;
        const float right = x + half;
        if (config->boxes_enabled) {
            append(commands, capacity, count, ONESHOT_DEBUG_COMMAND_RECT,
                   left, top, config->box_width, config->box_height, color, e.id);
        }
        if (config->lines_enabled) {
            append(commands, capacity, count, ONESHOT_DEBUG_COMMAND_LINE,
                   center_x, bottom_y, x, y, color, e.id);
        }
        if (config->labels_enabled && e.label[0]) {
            append(commands, capacity, count, ONESHOT_DEBUG_COMMAND_LABEL,
                   left, top - 18.0f, right, top, color, e.id, e.label);
        }
    }
    return count;
}

extern "C" uint32_t oneshot_debug_overlay_api_version(void) {
    return 0x01000000u;
}
