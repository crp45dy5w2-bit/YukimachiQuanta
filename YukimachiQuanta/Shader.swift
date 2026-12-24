/// GPU で動く絵の具。番号は Lens.Kind とそろえる
enum Shader {
    static let source = """
    #include <metal_stdlib>
    using namespace metal;
    struct U { float4x4 vp; float4 right, up, eye, misc, sea; };
    struct I { float4 a, b, tint, k; };
    static float hash(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
    static float noise(float2 p) { float2 i = floor(p), f = fract(p); f = f * f * (3 - 2 * f);
        return mix(mix(hash(i), hash(i + float2(1, 0)), f.x), mix(hash(i + float2(0, 1)), hash(i + 1), f.x), f.y); }
    static float fbm(float2 p) { float s = 0, a = .5; for (int i = 0; i < 3; i++) { s += a * noise(p); p = p * 2.03 + 17.1; a *= .5; } return s; }

    struct F { float4 pos [[position]]; float2 uv; };
    vertex F full(uint i [[vertex_id]]) { float2 p = float2(i == 1 ? 3 : -1, i == 2 ? 3 : -1); return { float4(p, 1, 1), p }; }
    static float3 night(float2 uv) { return mix(float3(.0030, .0052, .0145), float3(.0085, .0150, .0380), smoothstep(-.2, 1.1, uv.y)); }
    fragment float4 backFrag(F in [[stage_in]]) {
        float2 g = in.pos.xy / 46, id = floor(g), q = fract(g) - .5 - (float2(hash(id + 3.1), hash(id + 7.7)) - .5) * .8; float r = hash(id);
        return float4(night(in.uv) + float3(.55, .66, .90) * step(.72, r) * exp(-dot(q, q) * 1400) * r * r * .5, 1); }

    // 海の面。高さは、場の値
    struct M { float4 pos [[position]]; float3 w, n; float3 dye; float2 uv; };
    vertex M seaVert(uint i [[vertex_id]], constant U &u [[buffer(0)]], const device float4 *c [[buffer(1)]]) {
        int nx = int(u.sea.w), x = int(i) % nx, z = int(i) / nx, nz = int(2 * u.sea.y / u.sea.z + 1.5); float d = u.sea.z;
        float4 v = c[i]; float l = c[z * nx + max(x - 1, 0)].w, r = c[z * nx + min(x + 1, nx - 1)].w, a = c[max(z - 1, 0) * nx + x].w, b = c[min(z + 1, nz - 1) * nx + x].w;
        float3 w = float3(x * d - u.sea.x, v.w, z * d - u.sea.y); float4 p = u.vp * float4(w, 1);
        return { p, w, normalize(float3(l - r, 2 * d, a - b)), v.rgb, p.xy / p.w };
    }
    fragment float4 seaFrag(M in [[stage_in]], constant U &u [[buffer(0)]]) {
        float t = u.misc.x; float2 g = in.w.xz; float3 V = normalize(u.eye.xyz - in.w), N = normalize(in.n);
        // 近づくほど見えてくる、こまかなゆらぎ
        float2 q = g / 34; float e = .30, n0 = fbm(q + float2(t * .22, -t * .17)), nx = fbm(q + float2(e, 0) + float2(t * .22, -t * .17)), nz = fbm(q + float2(0, e) + float2(t * .22, -t * .17));
        N = normalize(N + float3(n0 - nx, 0, n0 - nz) * .26);
        float3 L = normalize(float3(-.16, .50, -.85)), H = normalize(L + V);
        float facing = saturate(dot(N, V)), fres = pow(1 - facing, 3.5), spec = pow(saturate(dot(N, H)), 220.), wide = pow(saturate(dot(N, H)), 34.), slope = 1 - in.n.y;
        float3 c = mix(float3(.0040, .0105, .0300), float3(.0170, .0420, .0980), smoothstep(-13., 20., in.w.y) * .8 + .12 * n0);
        c += float3(.070, .125, .260) * fres * .60 + float3(.30, .46, .80) * wide * .075 + float3(.80, .90, 1.) * spec * .16 + float3(.10, .22, .46) * slope * 1.1;
        // 等高線と、升目
        float h = in.w.y / 5, hw = fwidth(h); float iso = smoothstep(hw * 1.3, 0., abs(fract(h + .5) - .5)) * saturate(abs(in.w.y) / 6) * smoothstep(.7, .25, hw);
        c += float3(.16, .32, .58) * iso * .22;
        float2 s = g / 50, sw = fwidth(s), m = smoothstep(sw * 1.2, float2(0), abs(fract(s + .5) - .5)); c += float3(.10, .17, .32) * max(m.x, m.y) * .13;
        // 粒の通ったところは、その色に光る
        float3 dye = in.dye / (1 + .35 * max(in.dye.r, max(in.dye.g, in.dye.b))); c += dye * (.26 + .55 * wide + .9 * spec + .8 * slope + .18 * n0) * .62;
        float2 o = abs(g) / u.sea.xy; float edge = smoothstep(1., .62, length(pow(o, float2(2.6)))); 
        c = mix(night(in.uv), c, edge);
        return float4(c, 1);
    }

    struct S { float4 pos [[position]]; float2 l; float px, t; float4 tint [[flat]], k [[flat]]; float2 size [[flat]]; int kind [[flat]]; float fade [[flat]]; };
    // a = 場所と大きさ、b = もうひとつの端と種類。リボンだけが、b の場所を使う
    vertex S spriteVert(uint v [[vertex_id]], uint i [[instance_id]], constant U &u [[buffer(0)]], constant I *s [[buffer(1)]]) {
        I q = s[i]; int kind = int(q.b.w + .5); float2 c = float2(v & 1 ? 1 : -1, v & 2 ? 1 : -1); float3 w; float2 l, size;
        if (kind >= 10) {
            float3 d = q.b.xyz - q.a.xyz; float len = max(length(d), 1e-3); float3 along = d / len, mid = (q.a.xyz + q.b.xyz) * .5, look = normalize(u.eye.xyz - mid * u.eye.w); if (u.eye.w < .5) look = float3(0, 0, 1);
            float3 side = normalize(cross(along, look) + 1e-5); size = float2(len * .5 + (kind == 10 ? 0 : q.a.w), q.a.w); l = c * size; w = mid + along * l.x + side * l.y;
        } else if (kind >= 7) { size = float2(q.a.w); l = c * q.a.w; w = q.a.xyz + float3(l.x, 0, l.y); }
        else { float k = q.a.w; if (kind == 1 && u.misc.z > 0) { float4 m = u.vp * float4(q.a.xyz, 1); k = clamp(k, 11 * u.misc.z * m.w / u.misc.y, 19 * u.misc.z * m.w / u.misc.y); }
            size = float2(k); l = c * k; w = q.a.xyz + u.right.xyz * l.x + u.up.xyz * l.y; }
        float4 p = u.vp * float4(w, 1); float px = u.misc.y / p.w;
        float2 o = abs(q.a.xz) / u.sea.xy; float fade = u.eye.w > .5 ? smoothstep(1.02, .80, max(o.x, o.y)) : 1;
        return { p, l, px, u.misc.x, q.tint, q.k, size, kind, fade };
    }
    fragment float4 spriteFrag(S in [[stage_in]], texture2d<float> glyphs [[texture(0)]]) {
        float2 l = in.l; float r = length(l), t = in.t, aa = 1 / in.px; float3 c = in.tint.rgb, o = 0; float cover = 0, al = in.tint.a * in.fade; float4 a = in.k; float seed = a.w;
        switch (in.kind) {
        case 0: { float k = r / a.x; o = (c * (exp(-k * k * 1.2) * 1.15 + exp(-k * 1.5) * .26) + float3(1) * exp(-k * k * 4.6) * 1.15) * smoothstep(4., 3., k); cover = exp(-k * k * 2.) * .8; break; }
        case 1: { // 文字
            constexpr sampler smp(filter::linear); float2 q = l / in.size; if (max(abs(q.x), abs(q.y)) > .98) discard_fragment(); int i = int(a.x + .5); float2 uv = (float2(i % 16, i / 16) + float2(q.x, -q.y) * .5 + .5) / float2(16, 5);
            float g = glyphs.sample(smp, uv).r; o = c * g; cover = g; break; }
        case 2: { // 重い粒とクォーク。中が、うずをまく
            float R = a.x, k = r / R, on = smoothstep(R + aa, R - aa, r), z = sqrt(max(0., 1 - k * k)), h = atan2(l.y, l.x), swirl = .5 + .5 * sin(h * 2 + k * 5 - t * 3.4 + seed * 12);
            o = c * on * (.24 + .42 * swirl * k + .60 * pow(1 - z, 2.)) + mix(c, float3(1), .4) * exp(-pow((r - R) / max(R * .10, aa), 2)) * .7 + c * (k > 1 ? exp(-(k - 1) * 2.6) * .34 * smoothstep(3.1, 2.2, k) : 0.);
            cover = on * .85; break; }
        case 3: { // 反対の粒。暗い玉に、光る輪
            float R = a.x, k = r / R, on = smoothstep(R + aa, R - aa, r); o = mix(c, float3(1), .25) * exp(-pow((r - R) / max(R * .16, aa * .9), 2)) * 1.25 + c * on * .10 + c * (k > 1 ? exp(-(k - 1) * 2.2) * .40 * smoothstep(3.4, 2.4, k) : 0.) + float3(1) * exp(-k * k * 22) * .55; cover = on * .85; break; }
        case 4: { // とびちる火花
            float s = 0; for (int i = 0; i < 18; i++) { float h = (i + hash(float2(i, seed)) * .8) * .349, v = .35 + .65 * hash(float2(seed * 3, i)), R = a.x * a.y * v; float2 dir = float2(cos(h), sin(h)), q = l - dir * R; float along = dot(q, dir), side = length(q - dir * along), len = 2 + a.y * .16 * (1 - a.x); s += exp(-side * side * .8) * exp(-pow(max(along > 0 ? along * 2.5 : -along, 0.) / len, 2) * 3); }
            o = (c + .25) * s * .9 + c * exp(-r * r / (a.y * a.y * .06)) * (1 - a.x) * 1.6; break; }
        case 5: { float k = r / a.x; o = c * exp(-k * k * 1.6) * smoothstep(1., .7, r / in.size.x); break; }
        case 7: { // 面にひろがる輪
            float R = a.x * a.y, d = (r - R) / (1.3 + aa); o = c * (exp(-d * d) * .8 + (r < R ? exp((r - R) / (6 + R * .12)) * .22 : 0.)); break; }
        case 8: { // 注いでいるあいだ、あつまってくる輪
            float R = a.y, k = r / R, h = atan2(l.y, l.x); float p = fract(k * 3 + t * 1.5); o = c * smoothstep(1., .55, k) * (exp(-pow((p - .5) * 7, 2)) * .5 * (.6 + .4 * sin(h * 6 + k * 9 + t * 4)) + exp(-k * k * 14) * .8) * smoothstep(.02, .12, k + .1); break; }
        case 9: { float d = abs(r - a.x); o = c * smoothstep(1.1 + aa, 1.1 - aa * .3, d) * step(.4, fract(atan2(l.y, l.x) * 20 / 6.28318 + t * .15)); break; }
        case 10: { float w = max(.55, aa * .6), d = abs(l.y); o = c * (smoothstep(w + aa, w - aa * .2, d) * .85 + exp(-d * d / 7) * .18) * mix(a.x, a.y, saturate(l.x / in.size.x * .5 + .5)); break; }
        case 11: { // 光の波束
            float e = exp(-pow(l.x / 15, 2)), y = 5 * sin(l.x * .62 - t * 14); o = c * e * (exp(-pow(l.y - y, 2) * .55) + exp(-l.y * l.y / 34) * .30); break; }
        case 12: { // クォークをむすぶひも
            float e = smoothstep(in.size.x, in.size.x - 8, abs(l.x)), thin = .6 + .4 * a.x, y = 3.2 * sin(l.x * .42 - t * 9) * thin; o = c * e * (exp(-pow(l.y - y, 2) * .8) + exp(-pow(l.y + y, 2) * .8) + exp(-l.y * l.y / 22) * .28) * (.55 + .5 * a.x); break; }
        }
        return float4(o * al, saturate(cover * min(al, 1.)));
    }

    // 光をにじませて、色をととのえる
    fragment float4 finish(F in [[stage_in]], constant float4 &p [[buffer(0)]], texture2d<float> tex [[texture(0)]]) {
        constexpr sampler smp(filter::linear, mip_filter::linear, address::clamp_to_edge);
        float2 v = in.uv * float2(.5, -.5) + .5; float3 c = tex.sample(smp, v, level(0)).rgb, b = 0; float2 px = 1 / float2(tex.get_width(), tex.get_height());
        for (int i = 2; i < 7; i++) { float2 o = px * exp2(float(i)) * .5; float l = i;
            b += (tex.sample(smp, v + o, level(l)).rgb + tex.sample(smp, v - o, level(l)).rgb + tex.sample(smp, v + float2(o.x, -o.y), level(l)).rgb + tex.sample(smp, v + float2(-o.x, o.y), level(l)).rgb) * .25; }
        c += b * (p.x > .5 ? .080 : .0);
        c = max(c, 0.) * 1.08; c = saturate((c * (2.51 * c + .20)) / (c * (2.43 * c + .66) + .19));
        c += (hash(floor(in.pos.xy) + fract(p.y) * 91) - .5) * .010 * p.x;
        return float4(c, 1);
    }
    """
}
