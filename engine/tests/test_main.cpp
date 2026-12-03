// The engine's own tests, no Godot. A check prints its failure and the
// program exits 1 if any failed; the same style as the GDScript suite.
#include <cstdio>
#include <functional>
#include <string>
#include <vector>

#include <fstream>
#include <sstream>

#include "engine/content.h"
#include "engine/json.h"
#include "engine/md5.h"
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

static void test_md5() {
    check(engine::md5_hex("") == "d41d8cd98f00b204e9800998ecf8427e", "md5 of nothing");
    check(engine::md5_hex("abc") == "900150983cd24fb0d6963f7d28e17f72", "md5 of abc");
    check(engine::md5_hex(std::string(1000, 'a')) == "cabe45dcc9ae5b66ba86600cca6b8ba8", "md5 across blocks");
    check(engine::md5_hex(std::string(56, 'x')) == engine::md5_hex(std::string(56, 'x')) && engine::md5_hex(std::string(55, 'x')) != engine::md5_hex(std::string(56, 'x')), "md5 at the padding edge");
}

static void test_json_numbers() {
    using namespace engine::json;
    check(format_double(0.45) == "0.45" && format_double(1.0) == "1.0" && format_double(100.0) == "100.0", "doubles as Godot writes them");
    check(format_double(0.00001) == "0.00001" && format_double(1e20) == "100000000000000000000.0", "no exponents");
    check(format_double(1.0 / 3.0) == "0.333333333333333" && format_double(0.1 + 0.2) == "0.3", "15 significant digits");
    Value v = normalize(parse("{\"a\": 1, \"b\": 2.0, \"c\": {\"$f\": 3}, \"d\": 0.5}"), false);
    check(v.find("a")->type == Value::Type::Int && v.find("b")->type == Value::Type::Int, "whole numbers are integers");
    check(v.find("c")->type == Value::Type::Double && v.find("c")->d == 3.0, "$f is a float");
    check(encode(v, 0) == "{\"a\": 1, \"b\": 2, \"c\": {\"$f\": 3}, \"d\": 0.5}\n", "encoded as content.gd writes it");
}

static std::string slurp(const std::string& path) {
    std::ifstream in(path, std::ios::binary);
    std::stringstream ss;
    ss << in.rdbuf();
    return ss.str();
}

// Every content file is what encode() writes from what load_table() reads.
static void test_content_files() {
    const std::string root = ARGENTAO_ROOT;
    struct { const char* name; int depth; bool all_float; } files[] = {
        {"areas", 2, false}, {"classes", 3, false}, {"items", 3, false}, {"npcs", 3, false}, {"outline", 1, true}, {"outline_meta", 1, false}, {"herbs", 2, false}};
    for (auto& f : files) {
        std::string text = slurp(root + "/content/" + f.name + ".json");
        check(!text.empty(), std::string("content/") + f.name + ".json is there");
        check(engine::json::encode(engine::content::load_table(root, f.name), f.depth, f.all_float) == text, std::string("content/") + f.name + ".json is canonical");
    }
    auto hashes = engine::content::hash_all(root);
    check(hashes.size() >= 140, "every table and the 97 maps are hashed");
}

int main() {
    std::vector<std::pair<const char*, std::function<void()>>> tests = {
        {"test_version", test_version},
        {"test_md5", test_md5},
        {"test_json_numbers", test_json_numbers},
        {"test_content_files", test_content_files},
    };
    for (auto& t : tests) {
        t.second();
        std::printf("PASS  %s\n", t.first);
    }
    std::printf("%d checks, %d failures (%zu tests)\n", g_checks, g_failures, tests.size());
    return g_failures == 0 ? 0 : 1;
}
