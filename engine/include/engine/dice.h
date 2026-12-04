#pragma once
// (Port of third-party code: see engine/THIRD_PARTY.md.)
// The dice of the rules (docs/ENGINE.md E2, G2): a port of Godot's RandomPCG
// (core/math/random_pcg.h, PCG32 by M. E. O'Neill) and of the four draws of
// sim/dice.gd, each consuming the generator exactly as the GDScript call does.
// Float arithmetic follows Godot's: randf and randf_range in float, randfn in
// float too (RandomNumberGenerator binds the real_t overloads).
#include <cstdint>

namespace engine {

class Dice {
public:
    static constexpr uint64_t DEFAULT_INC = 1442695040888963407ULL;

    explicit Dice(uint64_t seed = 12047754176567800795ULL);
    void seed(uint64_t seed);
    uint64_t state() const { return state_; }
    void set_state(uint64_t s) { state_ = s; }

    uint32_t rand();                   // pcg32_random_r
    uint32_t rand(uint32_t bounds);    // pcg32_boundedrand_r
    double randd();
    float randf();

    // The functions of sim/dice.gd.
    int64_t between(int64_t lo, int64_t hi);                 // randi_range
    double unit();                                           // randf
    double unit_between(double lo, double hi);               // randf_range
    double normal(double mean, double deviation);            // randfn

private:
    uint64_t state_ = 0;
    uint64_t inc_ = DEFAULT_INC;
};

}  // namespace engine
