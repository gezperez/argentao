#pragma once
// The calls a ported rule makes of the world, answered from the recording (docs/ENGINE.md E6c on): each is a reaction
// `kind:args=value@dice before@dice after`; the rule asks in its own order, takes the value and the dice after from the
// recording, and the replay fails when the reactions it makes differ from the recorded ones.
#include <cstdint>
#include <cstdlib>
#include <functional>
#include <string>
#include <utility>
#include <vector>

#include "engine/dice.h"

namespace engine::calls {

struct Answer {
    int64_t dice_after = 0;
    std::string value;
};

// `a;b;c` of reactions into the answers.
inline std::vector<Answer> parse(const std::string& reactions) {
    std::vector<Answer> out;
    size_t at = 0;
    while (at <= reactions.size()) {
        size_t semi = reactions.find(';', at);
        if (semi == std::string::npos) semi = reactions.size();
        const std::string re = reactions.substr(at, semi - at);
        at = semi + 1;
        if (re.empty()) continue;
        const size_t colon = re.find(':');
        const std::string rest = re.substr(colon + 1);
        const size_t a1 = rest.find('@');
        const size_t a2 = rest.find('@', a1 + 1);
        Answer n;
        n.dice_after = std::strtoll(rest.substr(a2 + 1).c_str(), nullptr, 10);
        const std::string head = rest.substr(0, a1);
        const size_t eq = head.find('=');
        if (eq != std::string::npos) n.value = head.substr(eq + 1);
        out.push_back(n);
    }
    return out;
}

struct Log {
    Dice& dice;
    std::vector<Answer> answers;
    size_t next = 0;
    std::vector<std::string> errors, out;
    // Driven by the world's own rows instead of a recording (docs/ENGINE.md E7a e1b): when set, a call is answered by this function, which
    // does what the world does (drawing the dice as it does) and returns the value; the reaction is noted as before.
    std::function<std::string(const std::string& kind, const std::string& args)> world;
    Log(Dice& d, std::vector<Answer> a) : dice(d), answers(std::move(a)) {}

    std::string call(const std::string& kind, const std::string& args) {
        std::string value;
        const int64_t before = int64_t(dice.state());
        int64_t after = before;
        if (world) {
            value = world(kind, args);
            after = int64_t(dice.state());
        } else if (next < answers.size()) {
            value = answers[next].value;
            after = answers[next].dice_after;
            ++next;
        } else {
            errors.push_back("the recording has no answer for " + kind + ":" + args);
        }
        out.push_back(kind + ":" + args + "=" + value + "@" + std::to_string(before) + "@" + std::to_string(after));
        dice.set_state(uint64_t(after));
        return value;
    }
    bool ask(const std::string& name, const std::string& args) { return call("ask", name + (args.empty() ? "" : "," + args)) == "1"; }
    std::string joined() const {
        std::string s;
        for (const auto& r : out) s += (s.empty() ? "" : ";") + r;
        return s;
    }
};

inline std::vector<std::string> split(const std::string& s, char sep) {
    std::vector<std::string> out;
    size_t at = 0;
    while (true) {
        const size_t k = s.find(sep, at);
        if (k == std::string::npos) {
            out.push_back(s.substr(at));
            return out;
        }
        out.push_back(s.substr(at, k - at));
        at = k + 1;
    }
}

}  // namespace engine::calls
