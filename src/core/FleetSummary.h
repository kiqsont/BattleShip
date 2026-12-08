#ifndef BS_CORE_FLEETSUMMARY_H
#define BS_CORE_FLEETSUMMARY_H

#include "core/Board.h"
#include "core/Types.h"

#include <vector>

namespace bs {

/// 一艘舰的只读快照：种类、长度、已命中格数。
/// 浮窗只关心"还剩几格没被打中"，因此不暴露坐标与朝向。
struct ShipLine {
    ShipType type = ShipType::Submarine;
    int length = 1;
    int hits = 0;

    bool isSunk() const { return length > 0 && hits >= length; }
};

/// 一方舰队的存量统计。纯数据，不含任何界面依赖。
struct SideFleet {
    std::vector<ShipLine> ships; ///< 按编制表顺序（战舰 → 巡洋舰 → 驱逐舰 → 潜水艇）
    int total = 0;               ///< 实际部署的舰数（正常开局等于编制 9）
    int remaining = 0;           ///< 尚未击沉的舰数
    int sunk = 0;                ///< 已击沉舰数
    int hitCells = 0;            ///< 所有舰被命中的格子总数
};

/// 从棋盘折算存量。只读，不修改任何状态、不触发任何信号。
SideFleet summarize(const Board& board);

} // namespace bs

#endif // BS_CORE_FLEETSUMMARY_H
