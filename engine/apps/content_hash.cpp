// Prints "<folder>/<name> <hash>" for every content table and map, in name
// order: tools/content_hash.gd prints the same lines from GDScript, and
// tools/native_test.sh compares the two (docs/ENGINE.md E1).
//   content_hash <repo root>
#include <cstdio>

#include "engine/content.h"

int main(int argc, char** argv) {
    if (argc < 2) {
        std::fprintf(stderr, "usage: content_hash <repo root>\n");
        return 2;
    }
    try {
        for (const auto& [name, hash] : engine::content::hash_all(argv[1])) std::printf("%s %s\n", name.c_str(), hash.c_str());
    } catch (const std::exception& e) {
        std::fprintf(stderr, "%s\n", e.what());
        return 1;
    }
    return 0;
}
