#pragma once
// The team rules of sim/ai/group.gd (docs/AI.md 4, docs/ENGINE.md E6e): whether someone would join (willing), whom to ask (invitee),
// the team's intent, a member's notes, its reasons to leave (check_leave) and leaving (leave), the blackboard (update, focus_now),
// and whom a mender heals first (ward_of). Each rule runs over the snapshot of the world it reads, recorded as a `group` line, and
// answers a text the replay compares with the recording's; the calls it makes of the world (a word said, a team left, a talk line)
// are reactions in order.
#include <string>
#include <vector>

#include "engine/calls.h"
#include "engine/json.h"

namespace engine::team {

// The text the rule answers for `in`; mismatching constants and unknown rules are put in `errors`.
std::string run(const std::string& rule, const json::Value& in, calls::Log& log, std::vector<std::string>& errors);

}  // namespace engine::team
