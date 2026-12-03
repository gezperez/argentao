#pragma once
// Loads the game's files (docs/ENGINE.md E1): content/*.json and maps/*.json,
// and names each by a hash both engines compute alike: the MD5 of the
// canonical text (json::encode, depth 0) of the normalised value.
#include <map>
#include <string>

#include "engine/json.h"

namespace engine::content {

// content/<name>.json, normalised as sim/content.gd's table() does (the
// outline's duel table, "outline", is all floats).
json::Value load_table(const std::string& root, const std::string& name);

// maps/<name>.json, normalised (whole numbers are integers).
json::Value load_map(const std::string& root, const std::string& name);

// "content/<name>" or "maps/<name>" -> hash, for every .json file of both
// folders, in name order.
std::map<std::string, std::string> hash_all(const std::string& root);

std::string hash_of(const json::Value& normalised, bool all_float);

}  // namespace engine::content
