#pragma once
// MD5 as a lowercase hex string: what Godot's String.md5_text() gives, so the
// two engines hash the same canonical text to the same name.
#include <string>

namespace engine {

std::string md5_hex(const std::string& data);

}  // namespace engine
