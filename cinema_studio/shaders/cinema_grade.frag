#version 460 core

precision mediump float;

#include <flutter/runtime_effect.glsl>

// Uniform floats (indices 0..17)
uniform vec2 uSize;          // 0, 1: Viewport pixel dimensions
uniform float uExposure;     // 2: Exposure in stops (-2.0 to +2.0)
uniform float uContrast;     // 3: Contrast multiplier (0.5 to 1.8)
uniform float uSaturation;   // 4: Master saturation (0.0 to 2.0)
uniform float uLutIntensity; // 5: 3D Hald LUT blend factor (0.0 to 1.0)
uniform float uVignette;     // 6: Vignette strength (0.0 to 1.0)
uniform float uHueShift;     // 7: Selective hue shift in normalized turns (-0.5 to 0.5)
uniform float uSelectiveSat; // 8: Selective orange/skin/warm boost (-1.0 to 1.0)
uniform vec3 uShadows;       // 9, 10, 11: Shadows color wheel RGB offset
uniform vec3 uMidtones;      // 12, 13, 14: Midtones color wheel RGB offset
uniform vec3 uHighlights;    // 15, 16, 17: Highlights color wheel RGB offset

// Samplers
uniform sampler2D uTexture;    // 0: Source video frame
uniform sampler2D uLutTexture; // 1: 512x512 Hald 3D LUT (8x8 tiles of 64x64)

out vec4 fragColor;

float getLuminance(vec3 c) {
    return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

vec3 rgb2hsl(vec3 c) {
    float maxC = max(max(c.r, c.g), c.b);
    float minC = min(min(c.r, c.g), c.b);
    float l = (maxC + minC) * 0.5;
    float s = 0.0;
    float h = 0.0;
    if (maxC != minC) {
        float d = maxC - minC;
        s = l > 0.5 ? d / (2.0 - maxC - minC) : d / (maxC + minC);
        if (maxC == c.r) {
            h = (c.g - c.b) / d + (c.g < c.b ? 6.0 : 0.0);
        } else if (maxC == c.g) {
            h = (c.b - c.r) / d + 2.0;
        } else {
            h = (c.r - c.g) / d + 4.0;
        }
        h /= 6.0;
    }
    return vec3(h, s, l);
}

float hue2rgb(float p, float q, float t) {
    if (t < 0.0) t += 1.0;
    if (t > 1.0) t -= 1.0;
    if (t < 1.0 / 6.0) return p + (q - p) * 6.0 * t;
    if (t < 0.5) return q;
    if (t < 2.0 / 3.0) return p + (q - p) * (2.0 / 3.0 - t) * 6.0;
    return p;
}

vec3 hsl2rgb(vec3 hsl) {
    if (hsl.y == 0.0) {
        return vec3(hsl.z);
    }
    float q = hsl.z < 0.5 ? hsl.z * (1.0 + hsl.y) : hsl.z + hsl.y - hsl.z * hsl.y;
    float p = 2.0 * hsl.z - q;
    return vec3(
        hue2rgb(p, q, hsl.x + 1.0 / 3.0),
        hue2rgb(p, q, hsl.x),
        hue2rgb(p, q, hsl.x - 1.0 / 3.0)
    );
}

// Samples a 512x512 Hald 3D LUT (64x64x64 cube packed in an 8x8 tile grid).
vec3 sampleHaldLut(vec3 color) {
    vec3 clamped = clamp(color, 0.0, 1.0);
    float blueColor = clamped.b * 63.0;

    vec2 quad1;
    quad1.y = floor(floor(blueColor) / 8.0);
    quad1.x = floor(blueColor) - (quad1.y * 8.0);

    vec2 quad2;
    quad2.y = floor(ceil(blueColor) / 8.0);
    quad2.x = ceil(blueColor) - (quad2.y * 8.0);

    float tileSize = 0.125; // 1.0 / 8.0
    float halfTexel = 0.5 / 512.0;
    float innerScale = tileSize - (1.0 / 512.0);

    vec2 texPos1;
    texPos1.x = (quad1.x * tileSize) + halfTexel + (innerScale * clamped.r);
    texPos1.y = (quad1.y * tileSize) + halfTexel + (innerScale * clamped.g);

    vec2 texPos2;
    texPos2.x = (quad2.x * tileSize) + halfTexel + (innerScale * clamped.r);
    texPos2.y = (quad2.y * tileSize) + halfTexel + (innerScale * clamped.g);

    vec3 lowColor = texture(uLutTexture, texPos1).rgb;
    vec3 highColor = texture(uLutTexture, texPos2).rgb;
    return mix(lowColor, highColor, fract(blueColor));
}

void main() {
    vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
    vec4 texel = texture(uTexture, uv);
    vec3 color = texel.rgb;

    // 1. Exposure in photographic stops: color * 2^exposure
    color *= exp2(uExposure);

    // 2. Luminance-masked 3-way color wheels (Lift / Gamma / Gain style offsets)
    float luma = getLuminance(clamp(color, 0.0, 1.0));
    float shadowMask = 1.0 - smoothstep(0.0, 0.45, luma);
    float highlightMask = smoothstep(0.55, 1.0, luma);
    float midtoneMask = clamp(1.0 - shadowMask - highlightMask, 0.0, 1.0);

    color += uShadows * shadowMask;
    color += uMidtones * midtoneMask;
    color += uHighlights * highlightMask;

    // 3. Contrast around filmic midpoint 0.5
    color = ((color - 0.5) * uContrast) + 0.5;
    color = clamp(color, 0.0, 1.0);

    // 4. Master saturation + selective HSL shift & warm/cool selective saturation
    float gray = getLuminance(color);
    color = mix(vec3(gray), color, uSaturation);

    if (abs(uHueShift) > 0.001 || abs(uSelectiveSat) > 0.001) {
        vec3 hsl = rgb2hsl(clamp(color, 0.0, 1.0));
        hsl.x = fract(hsl.x + uHueShift);
        // Emphasize skin/warm hues around 0.08 or apply selective saturation curve
        float warmWeight = 1.0 - smoothstep(0.0, 0.25, abs(hsl.x - 0.08));
        hsl.y = clamp(hsl.y * (1.0 + uSelectiveSat * (0.4 + 0.6 * warmWeight)), 0.0, 1.0);
        color = hsl2rgb(hsl);
    }

    // 5. 512x512 Hald 3D LUT blending
    if (uLutIntensity > 0.001) {
        vec3 lutColor = sampleHaldLut(color);
        color = mix(color, lutColor, clamp(uLutIntensity, 0.0, 1.0));
    }

    // 6. Optical Vignette
    if (uVignette > 0.001) {
        vec2 centered = uv - vec2(0.5);
        float dist = length(centered * vec2(1.0, uSize.y / max(uSize.x, 1.0)));
        float vig = smoothstep(0.32, 0.85, dist);
        color *= 1.0 - (vig * uVignette * 0.85);
    }

    fragColor = vec4(clamp(color, 0.0, 1.0), texel.a);
}
