// The engine's own tests, no Godot. A check prints its failure and the
// program exits 1 if any failed; the same style as the GDScript suite.
#include <cstdio>
#include <functional>
#include <string>
#include <vector>

#include "engine/version.h"

namespace {
int g_checks = 0;
int g_failures = 0;
}  // namespace

void check(bool ok, const std::string& what) {
    ++g_checks;
    if (!ok) {
        ++g_failures;
        std::printf("    assertion failed: %s\n", what.c_str());
    }
}

static void test_version() {
    check(engine::version().rfind("argentao-engine rules ", 0) == 0, "the version names the engine and its rules");
}

int main() {
    std::vector<std::pair<const char*, std::function<void()>>> tests = {
        {"test_version", test_version},
    };
    for (auto& t : tests) {
        t.second();
        std::printf("PASS  %s\n", t.first);
    }
    std::printf("%d checks, %d failures (%zu tests)\n", g_checks, g_failures, tests.size());
    return g_failures == 0 ? 0 : 1;
}
