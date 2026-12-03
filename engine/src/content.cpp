#include "engine/content.h"

#include <algorithm>
#include <filesystem>
#include <fstream>
#include <sstream>
#include <vector>

#include "engine/md5.h"

namespace engine::content {
namespace {

std::string read_file(const std::string& path) {
    std::ifstream in(path, std::ios::binary);
    if (!in) throw json::ParseError("cannot open " + path);
    std::stringstream ss;
    ss << in.rdbuf();
    return ss.str();
}

bool is_all_float(const std::string& name) { return name == "outline"; }

}  // namespace

json::Value load_table(const std::string& root, const std::string& name) {
    return json::normalize(json::parse(read_file(root + "/content/" + name + ".json")), is_all_float(name));
}

json::Value load_map(const std::string& root, const std::string& name) {
    return json::normalize(json::parse(read_file(root + "/maps/" + name + ".json")), false);
}

std::string hash_of(const json::Value& normalised, bool all_float) {
    return md5_hex(json::encode(normalised, 0, all_float));
}

std::map<std::string, std::string> hash_all(const std::string& root) {
    std::map<std::string, std::string> out;
    for (const char* folder : {"content", "maps"}) {
        std::vector<std::string> names;
        for (const auto& entry : std::filesystem::directory_iterator(root + "/" + folder)) {
            if (entry.path().extension() == ".json") names.push_back(entry.path().stem().string());
        }
        std::sort(names.begin(), names.end());
        for (const auto& name : names) {
            bool is_content = std::string(folder) == "content";
            json::Value v = is_content ? load_table(root, name) : load_map(root, name);
            out[std::string(folder) + "/" + name] = hash_of(v, is_content && is_all_float(name));
        }
    }
    return out;
}

}  // namespace engine::content
