// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Port of miuix-material GlassShadow / GLASS_SHADOW_SHADER (SilhouetteSdf + dispersion).
//
// Matches ShaderEffect's default vertex shader: qt_TexCoord0 is interpolated across the
// ShaderEffect item, which is the panel rect expanded by in_size.w on every side.
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 in_size;         // panel width, panel height, corner radius, pad
    vec4 in_shadowOffset; // offset x, offset y, 0, 0
    vec4 in_shadowShape;  // reach, dispersion, 0, 0
    vec4 in_shadowColor;  // rgb, strength
};

// ── MaterialAgsl.SilhouetteSdf (uniform radii, smoothing = 1) ────────────────

float roundedBoxSdf(vec2 p, vec2 b, float r) {
    vec2 d = p - b + r;
    return min(max(d.x, d.y), 0.0) + length(max(d, vec2(0.0))) - r;
}

float supercircleSdf(vec2 off, float tile) {
    vec2 q = max(vec2(0.0), (vec2(tile) + off) / tile);
    float hi = max(q.x, q.y);
    float ratio = (hi == 0.0) ? 0.0 : clamp(min(q.x, q.y) / hi, 0.0, 1.0);
    float fit = ((((-0.7391197269 * ratio + 2.4034927648) * ratio - 2.4907319173) * ratio
        + 0.4768708960) * ratio + 0.4747847594);
    float len = length(q);
    float distBase = (len + 1.0) - 1.0 / (1.0 - ratio * ratio * clamp(len, 0.0, 1.0) * fit);
    return min(max(tile + off.x, tile + off.y), 0.0) + tile * (distBase - 1.0);
}

float silhouetteSdf(vec2 local) {
    vec2 b = in_size.xy * 0.5;
    float r = min(in_size.z, min(b.x, b.y));
    vec2 p = abs(local - b);
    float box = roundedBoxSdf(p, b, r);
    float minHalf = min(b.x, b.y);
    if (r < 0.5 || (minHalf - r) <= 1.0)
        return box;
    float tile = min(1.5286649465560913 * r, minHalf);
    return supercircleSdf(p - b, tile);
}

void main() {
    float pad = in_size.w;
    vec2 panelCoord = qt_TexCoord0 * (in_size.xy + vec2(2.0 * pad)) - vec2(pad);
    float d = silhouetteSdf(panelCoord - in_shadowOffset.xy);
    float reach = max(in_shadowShape.x, 0.5);
    float t = clamp(1.0 - d / reach, 0.0, 1.0);
    float falloff = pow(t, 1.0 / max(in_shadowShape.y, 0.05));
    float a = falloff * in_shadowColor.a;
    fragColor = vec4(in_shadowColor.rgb * a, a) * qt_Opacity;
}
