#pragma once
// An insertion-ordered map for the small dictionaries of a body (effects,
// threat, skills, equipment...): docs/ENGINE.md E2 point 3. GDScript walks a
// Dictionary in insertion order; assigning an existing key keeps its place;
// erase then set puts the key last. This does exactly that. Eight pairs live
// inline in the body's record, more spill to the heap: no cap, no failure.
#include <array>
#include <cstddef>
#include <utility>
#include <vector>

namespace engine {

template <class K, class V, size_t N = 8>
class SmallMap {
public:
    using Pair = std::pair<K, V>;

    size_t size() const { return n_; }
    bool empty() const { return n_ == 0; }
    const Pair& at(size_t i) const { return i < N ? inline_[i] : heap_[i - N]; }
    Pair& at(size_t i) { return i < N ? inline_[i] : heap_[i - N]; }

    const V* find(const K& key) const {
        for (size_t i = 0; i < n_; ++i)
            if (at(i).first == key) return &at(i).second;
        return nullptr;
    }
    V* find(const K& key) {
        for (size_t i = 0; i < n_; ++i)
            if (at(i).first == key) return &at(i).second;
        return nullptr;
    }
    bool has(const K& key) const { return find(key) != nullptr; }

    // d[key] = value: in place when the key is there, else last.
    void set(const K& key, V value) {
        if (V* v = find(key)) {
            *v = std::move(value);
            return;
        }
        if (n_ < N) inline_[n_] = Pair(key, std::move(value));
        else heap_.emplace_back(key, std::move(value));
        ++n_;
    }

    // d.erase(key): the others keep their order.
    bool erase(const K& key) {
        for (size_t i = 0; i < n_; ++i) {
            if (!(at(i).first == key)) continue;
            for (size_t j = i; j + 1 < n_; ++j) at(j) = std::move(at(j + 1));
            if (n_ > N) heap_.pop_back();
            else inline_[n_ - 1] = Pair();
            --n_;
            return true;
        }
        return false;
    }

    void clear() {
        for (size_t i = 0; i < n_ && i < N; ++i) inline_[i] = Pair();
        heap_.clear();
        n_ = 0;
    }

private:
    std::array<Pair, N> inline_{};
    std::vector<Pair> heap_;
    size_t n_ = 0;
};

}  // namespace engine
