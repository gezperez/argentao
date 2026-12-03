// The numbers the C++ engine gives to skills, effects and slots: the position
// of each name in its content file (docs/ENGINE.md E4, "interning in E1 key
// order"). tools/intern_dump.gd writes the same from GDScript's tables;
// tools/native_test.sh fails if any number differs.
//   intern_dump <repo root>
#include <cstdio>

#include "engine/content.h"

int main(int argc, char** argv) {
    if (argc < 2) return 2;
    using engine::json::Value;
    for (const char* name : {"skill_labels", "effects", "slots"}) {
        Value v = engine::content::load_table(argv[1], name);
        int i = 0;
        if (v.type == Value::Type::Array) {
            for (const auto& x : v.a) std::printf("%s %d %s\n", name, i++, x.s.c_str());
        } else {
            for (const auto& kv : v.o) std::printf("%s %d %s\n", name, i++, kv.first.c_str());
        }
    }
    return 0;
}
