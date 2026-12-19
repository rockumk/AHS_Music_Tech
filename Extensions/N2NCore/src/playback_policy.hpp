#pragma once
#include <cstdint>
namespace n2n {
// Main-thread policy only. The host adapter validates live tokens and transport.
class PlaybackPolicy {
public:
    using Id = std::uint64_t;
    struct Ticket { Id session, generation; };
    enum class Reply { stage, ready, conflict, invalid };
    struct Request { Reply result; Ticket ticket; };
private:
    Id serial = 0;
    Ticket pending{}, active{};
    static bool same(Ticket a, Ticket b) {
        return a.session && a.session == b.session && a.generation == b.generation;
    }
public:
    Ticket owner() const { return active; }
    Request request(Id session) {
        if (!session) return {Reply::invalid, {}};
        if (active.session)
            return active.session == session ?
                Request{Reply::ready,active} : Request{Reply::conflict,{}};
        if (pending.session && pending.session != session) return {Reply::conflict,{}};
        if (!pending.session) pending = {session, ++serial};
        return {Reply::stage,pending};
    }
    // Acknowledge only a complete, validated snapshot in an inactive buffer.
    bool commit(Ticket t) {
        if (!same(t,pending)) return false;
        active=pending;
        pending={};
        return true;
    }
    // Called after cancellation or confirmed transport and reader shutdown.
    bool release(Ticket t) {
        if (same(t,pending)) pending={};
        else if (same(t,active)) active={};
        else return false;
        return true;
    }
};
}

