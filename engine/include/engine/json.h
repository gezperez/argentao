#pragma once
// JSON for the content files and the maps (docs/ENGINE.md E1), and the
// canonical text both engines hash. Reads what sim/content.gd reads and
// writes what its encode() writes, byte for byte:
//   - an integer is plain, a fraction as itself, a whole float {"$f": n};
//   - keys keep their order, tables and entries one per line down to a depth.
// A file's numbers are first normalised as content.gd's _decode does: a whole
// number written as a float becomes an integer (Godot's parser gives only
// floats), {"$f": n} becomes a float, unless the file is all floats.
#include <cstdint>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace engine::json {

struct Value;
using Array = std::vector<Value>;
using Object = std::vector<std::pair<std::string, Value>>;  // insertion order

struct Value {
    enum class Type { Null, Bool, Int, Double, String, Array, Object };
    Type type = Type::Null;
    bool b = false;
    int64_t i = 0;
    double d = 0.0;
    std::string s;
    Array a;
    Object o;

    static Value make_int(int64_t v) { Value x; x.type = Type::Int; x.i = v; return x; }
    static Value make_double(double v) { Value x; x.type = Type::Double; x.d = v; return x; }
    const Value* find(const std::string& key) const;  // object member or nullptr
};

struct ParseError : std::runtime_error {
    using std::runtime_error::runtime_error;
};

// Parses `text` (strict JSON). A number with no fraction or exponent is an
// Int, any other a Double.
Value parse(const std::string& text);

// content.gd's _decode: see the top of this file.
Value normalize(Value v, bool all_float);

// content.gd's encode(): `depth` levels one entry per line, the rest inline.
std::string encode(const Value& v, int depth = 2, bool all_float = false);

// A double as Godot's JSON.stringify writes it: fixed notation, 15 significant
// digits at most, always a decimal point.
std::string format_double(double d);

}  // namespace engine::json
