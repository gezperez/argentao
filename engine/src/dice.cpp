// A port of Godot's RandomPCG (MIT) and PCG32 (Apache-2.0): see engine/THIRD_PARTY.md.
#include "engine/dice.h"

#include <cmath>

namespace engine {

namespace {
constexpr uint64_t MULT = 6364136223846793005ULL;
constexpr double TAU = 6.2831853071795864769252867666;
constexpr double CMP_EPSILON = 0.00001;
}  // namespace

Dice::Dice(uint64_t s) { seed(s); }

uint32_t Dice::rand() {
    uint64_t old = state_;
    state_ = old * MULT + inc_;
    uint32_t xorshifted = uint32_t(((old >> 18u) ^ old) >> 27u);
    uint32_t rot = uint32_t(old >> 59u);
    return (xorshifted >> rot) | (xorshifted << ((~rot + 1u) & 31));
}

void Dice::seed(uint64_t s) {
    // pcg32_srandom_r(rng, initstate = s, initseq = DEFAULT_INC)
    state_ = 0;
    inc_ = (DEFAULT_INC << 1u) | 1u;
    rand();
    state_ += s;
    rand();
}

uint32_t Dice::rand(uint32_t bounds) {
    uint32_t threshold = (~bounds + 1u) % bounds;
    for (;;) {
        uint32_t r = rand();
        if (r >= threshold) return r % bounds;
    }
}

double Dice::randd() {
    uint32_t proto = rand();
    if (proto == 0) return 0;
    uint64_t hi = uint64_t(rand()) << 32;
    uint64_t significand = (hi | rand()) | 0x8000000000000001ULL;
    return std::ldexp(double(significand), -64 - __builtin_clz(proto));
}

float Dice::randf() {
    uint32_t proto = rand();
    if (proto == 0) return 0;
    return std::ldexp(float(rand() | 0x80000001u), -32 - __builtin_clz(proto));
}

int64_t Dice::between(int64_t lo, int64_t hi) {
    // GDScript passes 64-bit ints; Godot's RNG takes int (32 bits).
    int from = int(lo), to = int(hi);
    if (from == to) return from;
    int64_t mn = from < to ? from : to;
    int64_t mx = from < to ? to : from;
    uint32_t diff = uint32_t(mx - mn);
    if (diff == UINT32_MAX) return int64_t(rand()) + mn;
    return int64_t(rand(diff + 1u)) + mn;
}

double Dice::unit() { return double(randf()); }

double Dice::unit_between(double lo, double hi) {
    float from = float(lo), to = float(hi);
    float r = randf();
    float d = to - from;
    float p = r * d;
    return double(p + from);
}

double Dice::normal(double mean, double deviation) {
    // Godot's float overload: Math::cos and Math::log on floats, then the
    // double sqrt of (-2.0 * log), a double product, narrowed on return.
    float m = float(mean), dv = float(deviation);
    float temp = randf();
    if (temp < float(CMP_EPSILON)) temp += float(CMP_EPSILON);
    float c = ::cosf(float(TAU) * randf());
    float lg = ::logf(temp);
    double s = ::sqrt(-2.0 * double(lg));
    double r = double(m) + double(dv) * (double(c) * s);
    return double(float(r));
}

}  // namespace engine
