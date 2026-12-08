#include "core/FleetSummary.h"

#include <algorithm>

namespace bs {
namespace {

/// 编制表里的排序权重：战舰、巡洋舰、驱逐舰、潜水艇。
/// 枚举值是反过来的（Submarine = 0），所以不能直接按类型值排。
int fleetRank(ShipType type)
{
    for (int i = 0; i < kShipTypeCount; ++i) {
        if (kAllShipTypes[static_cast<std::size_t>(i)] == type)
            return i;
    }
    return kShipTypeCount;
}

} // namespace

SideFleet summarize(const Board& board)
{
    SideFleet fleet;
    fleet.ships.reserve(board.ships().size());

    for (const Ship& ship : board.ships()) {
        ShipLine line;
        line.type = ship.type();
        line.length = ship.length();
        line.hits = ship.hitCount();
        fleet.hitCells += line.hits;
        if (line.isSunk())
            ++fleet.sunk;
        else
            ++fleet.remaining;
        fleet.ships.push_back(line);
    }

    std::stable_sort(fleet.ships.begin(), fleet.ships.end(),
                     [](const ShipLine& a, const ShipLine& b) {
                         return fleetRank(a.type) < fleetRank(b.type);
                     });

    fleet.total = static_cast<int>(fleet.ships.size());
    return fleet;
}

} // namespace bs
