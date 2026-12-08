#include "core/Board.h"
#include "core/FleetSummary.h"
#include "core/Rules.h"

#include <QtTest>

using namespace bs;

/// 浮窗数据源：把一块棋盘折算成"每艘舰剩几格 / 沉了几艘 / 中弹几格"。
/// 纯函数，不碰界面，因此可以直接对着 Board 断言。
class FleetSummaryTest : public QObject
{
    Q_OBJECT

private slots:
    void emptyBoardSummarizesToNothing();
    void completeFleetWithoutShotsIsIntact();
    void summaryListsShipsInFleetTableOrder();
    void sinkingBattleshipCountsEveryHit();
    void damagedCruiserStaysRemainingButCountsHits();
    void allSunkLeavesNothingRemaining();
};

void FleetSummaryTest::emptyBoardSummarizesToNothing()
{
    Board board;
    const SideFleet fleet = summarize(board);

    QCOMPARE(fleet.total, 0);
    QCOMPARE(fleet.remaining, 0);
    QCOMPARE(fleet.sunk, 0);
    QCOMPARE(fleet.hitCells, 0);
    QVERIFY(fleet.ships.empty());
}

void FleetSummaryTest::completeFleetWithoutShotsIsIntact()
{
    Board board;
    QVERIFY(board.randomizeFleet());

    const SideFleet fleet = summarize(board);

    QCOMPARE(fleet.total, rules::totalShipCount());
    QCOMPARE(fleet.remaining, fleet.total);
    QCOMPARE(fleet.sunk, 0);
    QCOMPARE(fleet.hitCells, 0);

    for (const ShipLine& line : fleet.ships) {
        QCOMPARE(line.hits, 0);
        QVERIFY(!line.isSunk());
    }
}

void FleetSummaryTest::summaryListsShipsInFleetTableOrder()
{
    Board board;
    QVERIFY(board.randomizeFleet());

    const SideFleet fleet = summarize(board);

    // 顺序必须跟编制表一致：战舰 → 巡洋舰 → 驱逐舰 → 潜水艇，界面才能整行画出来。
    std::vector<ShipType> expected;
    for (const rules::FleetEntry& entry : rules::kFleet) {
        for (int i = 0; i < entry.count; ++i)
            expected.push_back(entry.type);
    }

    QCOMPARE(static_cast<int>(fleet.ships.size()), static_cast<int>(expected.size()));
    for (std::size_t i = 0; i < expected.size() && i < fleet.ships.size(); ++i)
        QVERIFY(fleet.ships.at(i).type == expected.at(i));
}

void FleetSummaryTest::sinkingBattleshipCountsEveryHit()
{
    Board board;
    QVERIFY(board.place(ShipType::Battleship, Coord(0, 0), Direction::Down));

    for (int row = 0; row < 4; ++row)
        QCOMPARE(board.shoot(Coord(row, 0)), row == 3 ? ShotResult::Sunk : ShotResult::Hit);

    const SideFleet fleet = summarize(board);
    QCOMPARE(fleet.total, 1);
    QCOMPARE(fleet.remaining, 0);
    QCOMPARE(fleet.sunk, 1);
    QCOMPARE(fleet.hitCells, 4);
    QVERIFY(fleet.ships.at(0).isSunk());
    QCOMPARE(fleet.ships.at(0).length, 4);
    QCOMPARE(fleet.ships.at(0).hits, 4);
}

void FleetSummaryTest::damagedCruiserStaysRemainingButCountsHits()
{
    Board board;
    QVERIFY(board.place(ShipType::Cruiser, Coord(0, 0), Direction::Right));
    QVERIFY(board.place(ShipType::Destroyer, Coord(5, 5), Direction::Down));

    QCOMPARE(board.shoot(Coord(0, 0)), ShotResult::Hit);
    QCOMPARE(board.shoot(Coord(0, 1)), ShotResult::Hit);
    QCOMPARE(board.shoot(Coord(9, 9)), ShotResult::Miss);

    const SideFleet fleet = summarize(board);
    QCOMPARE(fleet.total, 2);
    QCOMPARE(fleet.remaining, 2); // 受创不等于击沉
    QCOMPARE(fleet.sunk, 0);
    QCOMPARE(fleet.hitCells, 2);  // 落空不计入

    QCOMPARE(fleet.ships.at(0).type, ShipType::Cruiser);
    QCOMPARE(fleet.ships.at(0).hits, 2);
    QVERIFY(!fleet.ships.at(0).isSunk());
    QCOMPARE(fleet.ships.at(1).hits, 0);
}

void FleetSummaryTest::allSunkLeavesNothingRemaining()
{
    Board board;
    QVERIFY(board.randomizeFleet());

    for (const Ship& ship : board.ships()) {
        for (const Coord& coord : ship.cells())
            board.shoot(coord);
    }
    QVERIFY(board.allSunk());

    const SideFleet fleet = summarize(board);
    QCOMPARE(fleet.total, rules::totalShipCount());
    QCOMPARE(fleet.remaining, 0);
    QCOMPARE(fleet.sunk, fleet.total);
    // 舰队共占 20 格，全沉时每一格都是命中。
    QCOMPARE(fleet.hitCells, 20);
}

QTEST_APPLESS_MAIN(FleetSummaryTest)

#include "tst_fleet.moc"
