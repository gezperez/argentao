// Draws from the C++ dice for tools/native_test.sh: one line per draw with the
// result's 8 bytes in hex and the state after it. The same seeds and calls
// are made by tools/dice_dump.gd; the two outputs must be equal.
//   dice_dump <seed> <draws per function>
#include <cstdio>
#include <cstdlib>
#include <cstring>

#include "engine/dice.h"

static void line(const char* name, double v, uint64_t state) {
    unsigned char b[8];
    std::memcpy(b, &v, 8);
    std::printf("%s ", name);
    for (int i = 0; i < 8; ++i) std::printf("%02x", b[i]);
    std::printf(" %lld\n", (long long)state);
}

int main(int argc, char** argv) {
    if (argc < 3) return 2;
    uint64_t seed = uint64_t(std::strtoll(argv[1], nullptr, 10));
    int n = std::atoi(argv[2]);
    engine::Dice d(seed);
    std::printf("seed %lld state %lld\n", (long long)seed, (long long)d.state());
    for (int i = 0; i < n; ++i) {
        line("between", double(d.between(-3, 9 + i % 50)), d.state());
        line("between1", double(d.between(1, 6)), d.state());
        line("unit", d.unit(), d.state());
        line("unit_between", d.unit_between(0.5, 3.25 + i % 7), d.state());
        line("normal", d.normal(10.0, 2.5), d.state());
    }
    return 0;
}
