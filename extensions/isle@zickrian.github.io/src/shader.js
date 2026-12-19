// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 zickrian

// Effects that run a GLSL fragment snippet over what an actor paints, their uniforms set from JS: Shell's GLSL effect
// up to GNOME 50, Clutter's shader effect from 51.

import Clutter from 'gi://Clutter';
import Cogl from 'gi://Cogl';
import GObject from 'gi://GObject';
import Shell from 'gi://Shell';

// GNOME 46 and 47 name their snippet hooks themselves; later ones use Cogl's.
const FRAGMENT = Shell.SnippetHook?.FRAGMENT ?? Cogl.SnippetHook.FRAGMENT;

/** GLSL for where the pixel drawn is on an actor `size` big at whole pixels, in its units: the effect's texture is 3
 * pixels larger than the actor, 2 of them before it (Clutter's `_clutter_actor_box_enlarge_for_effects`). */
export const effectPoint = size => `(cogl_tex_coord_in[0].xy * (${size} + 3.0) - 2.0)`;

/**
 * Shared GLSL outline SDF for the island's shape, glass backdrop, views clip, split pills, and rim glow.
 * Uniforms required: `vec4 body` (left, right, top, bottom), `vec4 corner` (radius, shoulder, split, separation),
 * `vec4 pill` (crown, gap, goo, isSplit).
 */
export const OUTLINE = `
vec3 edgeMin(vec3 a, vec3 b) {
    return a.x < b.x ? a : b;
}
vec3 edgeMax(vec3 a, vec3 b) {
    return a.x > b.x ? a : b;
}
vec3 notchCurve(vec2 p, float left, float right, float top, float bottom, float sh, float rad) {
    float midX = 0.5 * (left + right);
    float side = p.x <= midX ? 1.0 : -1.0;
    float qx = midX - abs(p.x - midX);
    float x0 = left - sh;
    float x1 = min(midX, left + rad * 1.25);
    vec2 P0 = vec2(x0, top);
    vec2 P1 = vec2(mix(x0, x1, 0.55), top);
    vec2 P2 = vec2(mix(x0, x1, 0.45), bottom);
    vec2 P3 = vec2(x1, bottom);

    vec2 prev = P0;
    float bestD2 = 1e12;
    vec2 bestDiff = vec2(1.0, 0.0);
    float curveXatY = qx <= x0 ? x0 : x1;
    for (int i = 1; i <= 12; i++) {
        float t = float(i) / 12.0;
        float u = 1.0 - t;
        vec2 cur = u * u * u * P0 + 3.0 * u * u * t * P1 + 3.0 * u * t * t * P2 + t * t * t * P3;
        vec2 seg = cur - prev;
        float len2 = max(dot(seg, seg), 1e-6);
        float h = clamp(dot(vec2(qx, p.y) - prev, seg) / len2, 0.0, 1.0);
        vec2 pt = prev + seg * h;
        vec2 diff = vec2(qx, p.y) - pt;
        float d2 = dot(diff, diff);
        if (d2 < bestD2) {
            bestD2 = d2;
            bestDiff = diff;
        }
        if (p.y >= prev.y && p.y <= cur.y && (cur.y - prev.y) > 1e-5) {
            float fy = (p.y - prev.y) / (cur.y - prev.y);
            curveXatY = mix(prev.x, cur.x, fy);
        }
        prev = cur;
    }
    bool insideWall = true;
    if (p.y < top)
        insideWall = (qx >= x0);
    else if (p.y <= bottom)
        insideWall = (qx >= curveXatY);
    else
        insideWall = (qx >= x1);

    float dist = sqrt(bestD2);
    vec2 n = dist > 1e-4 ? (bestDiff / dist) : vec2(1.0, 0.0);
    if (!insideWall) {
        dist = -dist;
        n = -n;
    }
    n.x *= side;
    vec3 res = vec3(dist, n);
    vec3 botEdge = vec3(bottom - p.y, 0.0, 1.0);
    if (botEdge.x < res.x) res = botEdge;
    return res;
}
vec3 origOutlineBody(vec2 q) {
    if (pill.w > 0.0) {
        float r = (body.w - max(pill.y, 0.0)) * 0.5;
        float cy = max(pill.y, 0.0) + r;
        float step = 2.0 * r + corner.w;
        float n = clamp(floor((corner.z + corner.w) / step + 0.5), 1.0, 3.0);
        float end = body.y - n * 2.0 * r - (n - 1.0) * corner.w;
        vec2 near = vec2(q.x - clamp(q.x, body.x + r, end - corner.w - r), q.y - cy);
        float inside = r - length(near);
        for (int i = 0; i < 3; i++) {
            if (float(i) >= n)
                break;
            vec2 offset = vec2(q.x - (end + r + float(i) * step), q.y - cy);
            float other = r - length(offset);
            float h = pill.z > 0.0 ? max(pill.z - abs(inside - other), 0.0) / pill.z : 0.0;
            if (other > inside)
                near = offset;
            inside = max(inside, other) + h * h * pill.z * 0.25;
        }
        return vec3(inside, near / max(length(near), 0.0001));
    }
    float gap = max(pill.y, 0.0);
    bool isPill = pill.x > 0.0 || pill.y > 0.0;
    bool lower = !isPill || q.y >= 0.5 * (gap + body.w);
    float r = lower ? corner.x : pill.x;
    vec2 c = vec2(clamp(q.x, body.x + r, body.y - r), lower ? min(q.y, body.w - r) : max(q.y, gap + r));
    float off = length(q - c);
    if (off > 0.0)
        return vec3(r - off, (q - c) / off);
    vec3 sides = edgeMin(edgeMin(vec3(q.x - body.x, 1.0, 0.0), vec3(body.y - q.x, 1.0, 0.0)), vec3(body.w - q.y, 0.0, 1.0));
    return isPill ? edgeMin(sides, vec3(q.y - gap, 0.0, 1.0)) : sides;
}
vec3 outlineFlare(vec2 q, float x, float side) {
    float sh = corner.y;
    vec2 c = vec2(x - side * sh, body.z + sh);
    float off = max(length(q - c), 0.0001);
    vec3 arc = edgeMin(vec3(off - sh, (q - c) / off), vec3(c.y - q.y, 0.0, 1.0));
    return edgeMin(arc, edgeMin(vec3(sh + side * (q.x - x), 1.0, 0.0), vec3(sh - side * (q.x - x), 1.0, 0.0)));
}
vec3 origOutlineBeside(vec2 q) {
    float sh = corner.y;
    vec3 band = edgeMin(edgeMin(vec3(q.x - body.x + sh, 1.0, 0.0), vec3(body.y + sh - q.x, 1.0, 0.0)),
        vec3(body.z - q.y, 0.0, 1.0));
    if (sh <= 0.0)
        return band;
    return edgeMax(band, edgeMax(outlineFlare(q, body.x, 1.0), outlineFlare(q, body.y, -1.0)));
}
vec3 outlineBody(vec2 q) {
    if (pill.x <= 0.0 && pill.y <= 0.0 && pill.w <= 0.0 && corner.y > 0.0 && body.z <= 0.5 && (body.w - body.z) < 48.0) {
        float ob = clamp((body.w - body.z - 40.0) / 8.0, 0.0, 1.0);
        vec3 cmp = notchCurve(q, body.x, body.y, body.z, body.w, corner.y, corner.x);
        if (ob <= 0.0)
            return cmp;
        vec3 orig = edgeMax(origOutlineBody(q), origOutlineBeside(q));
        return vec3(mix(cmp.x, orig.x, ob), normalize(mix(cmp.yz, orig.yz, ob) + vec2(0.0, 1e-5)));
    }
    return origOutlineBody(q);
}
vec3 outlineBeside(vec2 q) {
    if (pill.x <= 0.0 && pill.y <= 0.0 && pill.w <= 0.0 && corner.y > 0.0 && body.z <= 0.5 && (body.w - body.z) < 48.0)
        return vec3(-10000.0, 0.0, 0.0);
    return origOutlineBeside(q);
}
vec3 outlineShape(vec2 p, float drop) {
    vec3 s = edgeMax(outlineBody(p), outlineBeside(p));
    bool floating = pill.x > 0.0 || pill.y > 0.0 || pill.w > 0.0 || drop < -0.5;
    return floating ? edgeMin(s, vec3(p.y, 0.0, 1.0)) : s;
}
float coverage(vec3 edge, float pixel) {
    float a = max(abs(edge.y), abs(edge.z)), b = min(abs(edge.y), abs(edge.z));
    float u = edge.x * pixel, h = 0.5 * (a + b);
    if (u >= h)
        return 1.0;
    if (u <= -h)
        return 0.0;
    if (u < b - h)
        return (u + h) * (u + h) / (2.0 * a * b);
    if (u > h - b)
        return 1.0 - (h - u) * (h - u) / (2.0 * a * b);
    return (u + h - 0.5 * b) / a;
}
`;

/** Sets the uniforms in `values` ({name: a number, or an array for a vec}) that changed; redraws if any did. */
function setUniforms(effect, values) {
    let changed = false;
    for (const [name, value] of Object.entries(values)) {
        const list = typeof value === 'number' ? [value] : value;
        const old = effect._values[name];
        if (old && old.length === list.length && old.every((each, i) => each === list[i]))
            continue;
        effect._values[name] = [...list];
        effect.set_uniform_float(effect._locations?.[name] ?? name, list.length, list);
        changed = true;
    }
    if (changed)
        effect.queue_repaint();
}

/** A class of effect named `name` running `code` per pixel, with `uniforms` ({name: 1 to 4 floats}) and `functions`
 * declared before it. Its `setUniforms` takes the values that may have changed. */
export function shaderEffect(name, uniforms, code, functions = '') {
    const types = Object.entries(uniforms).map(([uniform, size]) => `uniform ${size === 1 ? 'float' : `vec${size}`} ${uniform};`);
    const declarations = `${types.join('\n')}\n${functions}`;
    const GTypeName = `IsleShader${name}`;
    if (Shell.GLSLEffect) {
        return GObject.registerClass({GTypeName}, class extends Shell.GLSLEffect {
            _init() {
                super._init();
                this._values = {};
                this._locations = Object.fromEntries(Object.keys(uniforms).map(uniform => [uniform, this.get_uniform_location(uniform)]));
            }

            vfunc_build_pipeline() {
                this.add_glsl_snippet(FRAGMENT, declarations, code, false);
            }

            setUniforms(values) {
                setUniforms(this, values);
            }
        });
    }
    return GObject.registerClass({GTypeName}, class extends Clutter.ShaderEffect {
        _init() {
            super._init();
            this._values = {};
        }

        vfunc_get_static_snippet() {
            return Cogl.Snippet.new(Cogl.SnippetHook.FRAGMENT, declarations, code);
        }

        setUniforms(values) {
            setUniforms(this, values);
        }
    });
}
