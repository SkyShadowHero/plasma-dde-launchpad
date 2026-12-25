// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
// Miuix EdgeStrokeShader with EdgePeak.Axial + SilhouetteSdf.
#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 in_size;        // width, height, corner radius, bevel
    vec4 in_stroke;      // width, color alpha, alpha multiplier, 0
    vec4 in_light1;      // dir xyz, intensity
    vec4 in_light2;      // dir xyz, intensity
    vec4 axis1;          // xy axis
    vec4 axis2;          // xy axis
};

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

vec3 rimNormal(vec2 coord, vec2 half2d, float sdf, float radius, float inner) {
    vec2 offset = coord - floor(half2d);
    vec2 folded = abs(offset);
    float depth = smoothstep(-inner, 0.0, sdf);
    vec3 point = vec3(folded, -sqrt(max(inner * inner - depth * depth, 0.0)));
    float bevel = max(radius, inner);
    vec2 reference = half2d - bevel;
    reference.x = min(reference.x, folded.x);
    reference.y = min(reference.y, folded.y);
    vec2 toPoint = point.xy - reference;
    float len = length(toPoint);
    reference += ((len > 0.0001) ? toPoint / len : vec2(0.0, 1.0)) * (bevel - inner);
    if (folded.x < reference.x || folded.y < reference.y)
        return vec3(0.0, 0.0, -1.0);
    vec3 normal = normalize(point - vec3(reference, 0.0));
    normal.xy *= sign(offset);
    return normal;
}

void main() {
    vec2 coord = qt_TexCoord0 * in_size.xy;
    vec2 half2d = in_size.xy * 0.5;
    float radius = min(in_size.z, min(half2d.x, half2d.y));
    float inner = max(in_size.w, 0.5);
    float sdf = silhouetteSdf(coord);
    float width = max(in_stroke.x, 0.75);
    float band = smoothstep(-width, -width + 1.0, sdf);
    vec3 rgb = vec3(in_stroke.y * band * band);
    vec3 normal = rimNormal(coord, half2d, sdf, radius, inner);
    float gate1 = max(dot(vec3(axis1.xy, 0.0), normal), 0.0);
    float lit1 = clamp(dot(normal, in_light1.xyz) * gate1, 0.0, 1.0);
    rgb += vec3(1.0) * (lit1 * lit1 * in_light1.w);
    float gate2 = max(dot(vec3(axis2.xy, 0.0), normal), 0.0);
    float lit2 = clamp(dot(normal, in_light2.xyz) * gate2, 0.0, 1.0);
    rgb += vec3(1.0) * (lit2 * lit2 * in_light2.w);
    float coverage = clamp(0.5 - sdf, 0.0, 1.0);
    vec3 light = rgb * (in_stroke.z * coverage);
    fragColor = vec4(light, 0.0) * qt_Opacity;
}
