#include "argentao_snapshot.h"

#include <godot_cpp/core/class_db.hpp>

#include <unordered_set>

using namespace godot;

void ArgentaoSnapshot::_bind_methods() {
    ClassDB::bind_method(D_METHOD("load", "root", "save_json"), &ArgentaoSnapshot::load);
    ClassDB::bind_method(D_METHOD("section", "viewer", "base_tick", "own_block", "held"), &ArgentaoSnapshot::section, DEFVAL(PackedInt32Array()));
    ClassDB::bind_method(D_METHOD("forget_before", "viewer", "tick"), &ArgentaoSnapshot::forget_before);
    ClassDB::bind_method(D_METHOD("forget", "viewer"), &ArgentaoSnapshot::forget);
    ClassDB::bind_method(D_METHOD("tick"), &ArgentaoSnapshot::tick);
    ClassDB::bind_method(D_METHOD("stats"), &ArgentaoSnapshot::stats);
}

bool ArgentaoSnapshot::load(const String &root, const String &save_json) {
    try {
        world_ = std::make_unique<engine::World>(engine::load_save(root.utf8().get_data(), save_json.utf8().get_data()));
    } catch (const std::exception &) {
        world_.reset();
        return false;
    }
    root_ = root.utf8().get_data();
    cells_.clear();
    return true;
}

PackedByteArray ArgentaoSnapshot::section(int viewer, int base_tick, const PackedByteArray &own_block, const PackedInt32Array &held) {
    PackedByteArray out;
    if (!world_) return out;
    const engine::Zone *zone = nullptr;
    std::string zname;
    for (const auto &kv : world_->zones)
        if (kv.second.slot.count(viewer)) {
            zone = &kv.second;
            zname = kv.first;
        }
    if (!zone) return out;
    Viewer &v = viewers_[viewer];
    static const engine::Sent none;
    const engine::Sent *base = &none;
    if (base_tick >= 0) {
        auto it = v.history.find(base_tick);
        if (it == v.history.end()) return out;
        base = &it->second;
    }
    auto cit = cells_.find(zname);
    if (cit == cells_.end()) cit = cells_.emplace(zname, engine::build_cells(*world_, *zone)).first;
    engine::SharedBlocks &sb = shared_[zname];
    std::vector<engine::Shown> now = engine::visible_to(*world_, *zone, cit->second, size_t(zone->slot.at(viewer)), engine::Box(),
                                                        v.view, world_->tick, &sb);
    if (own_block.size() > 0) {
        std::vector<uint8_t> block(own_block.ptr(), own_block.ptr() + own_block.size());
        engine::Shown me;
        me.id = viewer;
        if (!engine::fields_from_block(block, me.fields)) return out;
        now.insert(now.begin(), std::move(me));
    }
    // The send budget's held bodies: the viewer's own version stands (same fields, same version: no delta), the flags are current.
    if (held.size() > 0) {
        std::unordered_set<int32_t> hs;
        for (int64_t i = 0; i < held.size(); ++i) hs.insert(held[i]);
        for (engine::Shown &s : now) {
            if (!hs.count(s.id)) continue;
            auto o = base->find(s.id);
            if (o == base->end()) continue;
            s.fields = o->second.fields;
            s.ver = o->second.ver;
        }
    }
    engine::Sent next;
    std::vector<uint8_t> sec = engine::build_section(*base, now, next);
    v.history[world_->tick] = std::move(next);
    out.resize(int64_t(sec.size()));
    for (size_t i = 0; i < sec.size(); ++i) out.set(int64_t(i), sec[i]);
    return out;
}

void ArgentaoSnapshot::forget_before(int viewer, int tick) {
    auto it = viewers_.find(viewer);
    if (it == viewers_.end()) return;
    auto &h = it->second.history;
    h.erase(h.begin(), h.lower_bound(tick));
}

void ArgentaoSnapshot::forget(int viewer) {
    viewers_.erase(viewer);
}

int ArgentaoSnapshot::tick() const {
    return world_ ? int(world_->tick) : -1;
}

Dictionary ArgentaoSnapshot::stats() const {
    Dictionary d;
    int64_t built = 0, reused = 0, kept = 0;
    for (const auto &kv : shared_) {
        built += int64_t(kv.second.built);
        reused += int64_t(kv.second.reused);
        kept += int64_t(kv.second.kept);
    }
    d["built"] = built;
    d["reused"] = reused;
    d["kept"] = kept;
    return d;
}
