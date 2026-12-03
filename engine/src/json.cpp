#include "engine/json.h"

#include <charconv>
#include <cmath>
#include <cstdio>
#include <cstdlib>

namespace engine::json {

const Value* Value::find(const std::string& key) const {
    for (const auto& kv : o)
        if (kv.first == key) return &kv.second;
    return nullptr;
}

namespace {

struct Parser {
    const std::string& t;
    size_t p = 0;

    [[noreturn]] void fail(const char* what) const {
        throw ParseError(std::string("json: ") + what + " at byte " + std::to_string(p));
    }
    void ws() {
        while (p < t.size() && (t[p] == ' ' || t[p] == '\t' || t[p] == '\n' || t[p] == '\r')) ++p;
    }
    bool eat(char c) {
        ws();
        if (p < t.size() && t[p] == c) { ++p; return true; }
        return false;
    }
    void expect(char c) {
        if (!eat(c)) fail("unexpected character");
    }
    static void utf8(std::string& out, uint32_t cp) {
        if (cp < 0x80) out += char(cp);
        else if (cp < 0x800) { out += char(0xC0 | cp >> 6); out += char(0x80 | (cp & 63)); }
        else if (cp < 0x10000) { out += char(0xE0 | cp >> 12); out += char(0x80 | ((cp >> 6) & 63)); out += char(0x80 | (cp & 63)); }
        else { out += char(0xF0 | cp >> 18); out += char(0x80 | ((cp >> 12) & 63)); out += char(0x80 | ((cp >> 6) & 63)); out += char(0x80 | (cp & 63)); }
    }
    uint32_t hex4() {
        if (p + 4 > t.size()) fail("short \\u escape");
        uint32_t v = 0;
        for (int i = 0; i < 4; ++i) {
            char c = t[p++];
            v <<= 4;
            if (c >= '0' && c <= '9') v |= c - '0';
            else if (c >= 'a' && c <= 'f') v |= c - 'a' + 10;
            else if (c >= 'A' && c <= 'F') v |= c - 'A' + 10;
            else fail("bad \\u escape");
        }
        return v;
    }
    std::string str() {
        expect('"');
        std::string out;
        while (true) {
            if (p >= t.size()) fail("unterminated string");
            char c = t[p++];
            if (c == '"') return out;
            if (c != '\\') { out += c; continue; }
            if (p >= t.size()) fail("unterminated escape");
            char e = t[p++];
            switch (e) {
                case '"': out += '"'; break;
                case '\\': out += '\\'; break;
                case '/': out += '/'; break;
                case 'b': out += '\b'; break;
                case 'f': out += '\f'; break;
                case 'n': out += '\n'; break;
                case 'r': out += '\r'; break;
                case 't': out += '\t'; break;
                case 'u': {
                    uint32_t cp = hex4();
                    if (cp >= 0xD800 && cp < 0xDC00 && p + 1 < t.size() && t[p] == '\\' && t[p + 1] == 'u') {
                        p += 2;
                        uint32_t lo = hex4();
                        cp = 0x10000 + ((cp - 0xD800) << 10) + (lo - 0xDC00);
                    }
                    utf8(out, cp);
                    break;
                }
                default: fail("bad escape");
            }
        }
    }
    Value value() {
        ws();
        if (p >= t.size()) fail("unexpected end");
        char c = t[p];
        Value v;
        if (c == '{') {
            ++p;
            v.type = Value::Type::Object;
            if (eat('}')) return v;
            do {
                ws();
                std::string k = str();
                expect(':');
                Value x = value();
                bool replaced = false;
                for (auto& kv : v.o)
                    if (kv.first == k) { kv.second = std::move(x); replaced = true; break; }
                if (!replaced) v.o.emplace_back(std::move(k), std::move(x));
            } while (eat(','));
            expect('}');
            return v;
        }
        if (c == '[') {
            ++p;
            v.type = Value::Type::Array;
            if (eat(']')) return v;
            do v.a.push_back(value());
            while (eat(','));
            expect(']');
            return v;
        }
        if (c == '"') { v.type = Value::Type::String; v.s = str(); return v; }
        if (t.compare(p, 4, "true") == 0) { p += 4; v.type = Value::Type::Bool; v.b = true; return v; }
        if (t.compare(p, 5, "false") == 0) { p += 5; v.type = Value::Type::Bool; return v; }
        if (t.compare(p, 4, "null") == 0) { p += 4; return v; }
        size_t start = p;
        bool fractional = false;
        if (p < t.size() && t[p] == '-') ++p;
        while (p < t.size() && ((t[p] >= '0' && t[p] <= '9') || t[p] == '.' || t[p] == 'e' || t[p] == 'E' || t[p] == '+' || t[p] == '-')) {
            if (t[p] == '.' || t[p] == 'e' || t[p] == 'E') fractional = true;
            ++p;
        }
        if (p == start) fail("unexpected character");
        std::string num = t.substr(start, p - start);
        if (!fractional) {
            int64_t i = 0;
            auto r = std::from_chars(num.data(), num.data() + num.size(), i);
            if (r.ec == std::errc() && r.ptr == num.data() + num.size()) return Value::make_int(i);
        }
        char* end = nullptr;
        double d = std::strtod(num.c_str(), &end);
        if (end != num.c_str() + num.size()) fail("bad number");
        return Value::make_double(d);
    }
};

constexpr double kWhole = 9.0e15;

void escape(std::string& out, const std::string& s) {
    out += '"';
    for (unsigned char c : s) {
        switch (c) {
            case '"': out += "\\\""; break;
            case '\\': out += "\\\\"; break;
            case '\b': out += "\\b"; break;
            case '\f': out += "\\f"; break;
            case '\n': out += "\\n"; break;
            case '\r': out += "\\r"; break;
            case '\t': out += "\\t"; break;
            default:
                if (c < 0x20) {
                    char buf[8];
                    std::snprintf(buf, sizeof buf, "\\u%04x", c);
                    out += buf;
                } else {
                    out += char(c);
                }
        }
    }
    out += '"';
}

void write(std::string& out, const Value& v, int depth, int level, bool all_float) {
    std::string pad(size_t(level) + 1, '\t');
    std::string end(size_t(level), '\t');
    switch (v.type) {
        case Value::Type::Null: out += "null"; return;
        case Value::Type::Bool: out += v.b ? "true" : "false"; return;
        case Value::Type::Int: out += std::to_string(v.i); return;
        case Value::Type::String: escape(out, v.s); return;
        case Value::Type::Double:
            if (!all_float && v.d == std::floor(v.d) && std::fabs(v.d) < kWhole) {
                out += "{\"$f\": " + std::to_string(int64_t(v.d)) + "}";
            } else {
                out += format_double(v.d);
            }
            return;
        case Value::Type::Array: {
            if (v.a.empty()) { out += "[]"; return; }
            bool lines = level < depth;
            out += lines ? "[\n" + pad : "[";
            for (size_t k = 0; k < v.a.size(); ++k) {
                if (k) out += lines ? ",\n" + pad : ", ";
                write(out, v.a[k], depth, level + 1, all_float);
            }
            out += lines ? "\n" + end + "]" : "]";
            return;
        }
        case Value::Type::Object: {
            if (v.o.empty()) { out += "{}"; return; }
            bool lines = level < depth;
            out += lines ? "{\n" + pad : "{";
            for (size_t k = 0; k < v.o.size(); ++k) {
                if (k) out += lines ? ",\n" + pad : ", ";
                escape(out, v.o[k].first);
                out += ": ";
                write(out, v.o[k].second, depth, level + 1, all_float);
            }
            out += lines ? "\n" + end + "}" : "}";
            return;
        }
    }
}

}  // namespace

Value parse(const std::string& text) {
    Parser ps{text};
    Value v = ps.value();
    ps.ws();
    if (ps.p != text.size()) ps.fail("trailing characters");
    return v;
}

Value normalize(Value v, bool all_float) {
    switch (v.type) {
        case Value::Type::Object:
            if (v.o.size() == 1 && v.o[0].first == "$f") {
                const Value& n = v.o[0].second;
                return Value::make_double(n.type == Value::Type::Int ? double(n.i) : n.d);
            }
            for (auto& kv : v.o) kv.second = normalize(std::move(kv.second), all_float);
            return v;
        case Value::Type::Array:
            for (auto& x : v.a) x = normalize(std::move(x), all_float);
            return v;
        case Value::Type::Double:
            if (!all_float && v.d == std::floor(v.d) && std::fabs(v.d) < kWhole) return Value::make_int(int64_t(v.d));
            return v;
        case Value::Type::Int:
            return all_float ? Value::make_double(double(v.i)) : v;
        default:
            return v;
    }
}

std::string encode(const Value& v, int depth, bool all_float) {
    std::string out;
    write(out, v, depth, 0, all_float);
    out += '\n';
    return out;
}

std::string format_double(double d) {
    if (d == 0.0) return "0.0";
    char buf[64];
    std::snprintf(buf, sizeof buf, "%.15g", d);
    std::string s = buf;
    size_t e = s.find('e');
    if (e != std::string::npos) {
        int exp10 = std::atoi(s.c_str() + e + 1);
        int decimals = exp10 < 0 ? 14 - exp10 : (14 - exp10 > 0 ? 14 - exp10 : 0);
        std::snprintf(buf, sizeof buf, "%.*f", decimals, d);
        s = buf;
        if (s.find('.') != std::string::npos) {
            while (s.back() == '0') s.pop_back();
            if (s.back() == '.') s += '0';
        }
    }
    if (s.find('.') == std::string::npos) s += ".0";
    return s;
}

}  // namespace engine::json
