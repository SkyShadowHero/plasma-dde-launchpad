// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Glass popup surface: Miuix GLASS_COLOR_BLEND_SHADER (PopupViewGlass light/dark)
// + bloom EdgeStroke shader (GlassEdgeStrokes.SmallLight/SmallDark, Vertical peak)
// + SilhouetteSdf mask, all over the 60dp-blurred backdrop texture in `source`.
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 in_layer0;       // GlassColorLayer 0: straight rgba
    vec4 in_layer1;       // GlassColorLayer 1
    vec4 in_layer2;       // GlassColorLayer 2
    vec4 in_modes;        // mode 0, mode 1, mode 2, live layer count
    vec4 in_size;         // panel width, panel height, corner radius, blur pad
    vec4 in_flags;        // hasBackdrop, 0, 0, 0
    vec4 in_fallback;     // containerColor rgba
    vec4 in_strokeColor;  // stroke rgb, stroke opacity
    vec4 in_strokeBand;   // band width, bevel, 0, 0
    vec4 in_strokeMisc;   // stroke alpha multiplier, 0, 0, 0
    vec4 in_light1;       // direction xyz, intensity
    vec4 in_light1Color;  // colour rgb
    vec4 in_light2;       // direction xyz, intensity
    vec4 in_light2Color;  // colour rgb
};

layout(binding = 1) uniform sampler2D source;

// ── GLASS_COLOR_BLEND_SHADER ────────────────────────────────────────────────

const vec3 kLumWeights = vec3(0.3, 0.59, 0.11);

float lumOf(vec3 c) {
    return dot(c, kLumWeights);
}

vec3 clipColor(vec3 c) {
    float l = lumOf(c);
    float n = min(min(c.r, c.g), c.b);
    float x = max(max(c.r, c.g), c.b);
    if (n < 0.0)
        c = l + (c - l) * l / max(l - n, 0.0001);
    if (x > 1.0)
        c = l + (c - l) * (1.0 - l) / max(x - l, 0.0001);
    return c;
}

vec3 setLum(vec3 c, float l) {
    return clipColor(c + (l - lumOf(c)));
}

float softLightChannel(float d, float s) {
    float dd = (d <= 0.25) ? ((16.0 * d - 12.0) * d + 4.0) * d : sqrt(d);
    return (s <= 0.5)
        ? d - (1.0 - 2.0 * s) * d * (1.0 - d)
        : d + (2.0 * s - 1.0) * (dd - d);
}

vec3 blendLayer(vec3 d, vec4 layer, float mode) {
    vec3 s = layer.rgb;
    float a = layer.a;
    int m = int(mode + 0.5);
    vec3 b;
    if (m == 1) {
        // plus darker: subtractive
        return clamp(d - a * (1.0 - s), 0.0, 1.0);
    } else if (m == 2) {
        // plus lighter
        return clamp(d + a * s, 0.0, 1.0);
    } else if (m == 3) {
        b = vec3(
            softLightChannel(d.r, s.r),
            softLightChannel(d.g, s.g),
            softLightChannel(d.b, s.b)
        );
    } else if (m == 4) {
        // hard light: the layer decides
        b = mix(1.0 - 2.0 * (1.0 - s) * (1.0 - d), 2.0 * s * d, step(s, vec3(0.5)));
    } else if (m == 5) {
        // overlay: the backdrop decides
        b = mix(1.0 - 2.0 * (1.0 - d) * (1.0 - s), 2.0 * d * s, step(d, vec3(0.5)));
    } else if (m == 6) {
        b = setLum(d, lumOf(s));
    } else if (m == 7) {
        b = min(vec3(1.0), d / max(1.0 - s, vec3(0.0001)));
    } else if (m == 8) {
        b = 1.0 - min(vec3(1.0), (1.0 - d) / max(s, vec3(0.0001)));
    } else {
        b = s;
    }
    return clamp(mix(d, b, a), 0.0, 1.0);
}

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

// ── EdgeStrokeShader (EdgePeak.Vertical) ─────────────────────────────────────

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

vec3 edgeStrokeLights(vec3 normal) {
    vec3 rgb = vec3(0.0);
    // Vertical gate: primary owns the upper half of the rim, secondary the lower.
    float lit1 = clamp(dot(normal, in_light1.xyz) * (-normal.y), 0.0, 1.0);
    rgb += in_light1Color.rgb * (lit1 * lit1 * in_light1.w);
    float lit2 = clamp(dot(normal, in_light2.xyz) * normal.y, 0.0, 1.0);
    rgb += in_light2Color.rgb * (lit2 * lit2 * in_light2.w);
    return rgb;
}

void main() {
    vec2 size = in_size.xy;
    float radius = min(in_size.z, min(size.x, size.y) * 0.5);
    float pad = in_size.w;
    vec2 coord = qt_TexCoord0 * size;

    float sdf = silhouetteSdf(coord);

    // 1. Glass material over the blurred backdrop (or the opaque fallback).
    vec3 body;
    if (in_flags.x > 0.5) {
        vec2 uv = (coord + vec2(pad)) / (size + vec2(2.0 * pad));
        vec4 src = texture(source, uv);
        if (src.a <= 0.0001) {
            body = in_fallback.rgb;
        } else {
            vec3 d = src.rgb / src.a;
            d = blendLayer(d, in_layer0, in_modes.x);
            if (in_modes.w > 1.5)
                d = blendLayer(d, in_layer1, in_modes.y);
            if (in_modes.w > 2.5)
                d = blendLayer(d, in_layer2, in_modes.z);
            body = d;
        }
    } else {
        body = in_fallback.rgb;
    }

    // 2. Bloom edge stroke, additive over the glass body, inside the silhouette.
    vec3 light = vec3(0.0);
    {
        vec2 half2d = size * 0.5;
        vec2 folded = abs(coord - half2d);
        float inner = max(in_strokeBand.y, 0.5);
        float bevel = max(radius, inner);
        bool interior = folded.x < half2d.x - bevel && folded.y < half2d.y - bevel;
        if (!interior) {
            float width = max(in_strokeBand.x, 0.75);
            float band = smoothstep(-width, -width + 1.0, sdf);
            vec3 rgb = in_strokeColor.rgb * (in_strokeColor.a * band * band);
            vec3 normal = rimNormal(coord, half2d, sdf, radius, inner);
            rgb += edgeStrokeLights(normal);
            float coverage = clamp(0.5 - sdf, 0.0, 1.0);
            light = rgb * (in_strokeMisc.x * coverage);
        }
    }

    // 3. Silhouette coverage, premultiplied output (Miuix composites body, then adds the
    //    bloom stroke with BlendMode.Plus and trims both with the silhouette mask).
    float coverage = clamp(0.5 - sdf, 0.0, 1.0);
    vec3 color = body * coverage + light;
    fragColor = vec4(color, coverage) * qt_Opacity;
}
