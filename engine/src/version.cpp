#include "engine/version.h"

namespace engine {

std::string version() {
    return "argentao-engine rules " + std::to_string(kRulesVersion) + " (c++" + std::to_string(__cplusplus / 100 % 100) + ")";
}

}  // namespace engine
