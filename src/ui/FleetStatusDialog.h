#ifndef BS_UI_FLEETSTATUSDIALOG_H
#define BS_UI_FLEETSTATUSDIALOG_H

#include "core/FleetSummary.h"
#include "core/GameSession.h"
#include "core/Types.h"

#include <QDialog>

#include <array>

namespace bs {
namespace ui {

class ThemeButton;

/// 对局情况浮窗：只读的战报卡片。
///
/// 结构不过是「谁还剩什么」，因此不建控件树，整张卡片一次性画出来：
/// 45% 墨色遮罩铺满父窗口，中间一张 420 宽的纸面卡片，四行舰体条码按舰种对齐。
/// 唯一的真实控件是右下角的「关闭」按钮。
class FleetStatusDialog : public QDialog
{
    Q_OBJECT

public:
    static constexpr int kCardWidth = 420;
    static constexpr int kCardHeight = 380;

    explicit FleetStatusDialog(const GameSession& session, QWidget* parent = nullptr);

    /// 打开瞬间的存量快照（之后对局变化也不会影响这张卡片）。
    const SideFleet& fleet(Side side) const { return m_fleets[static_cast<std::size_t>(index(side))]; }
    Side currentSide() const { return m_current; }

    /// 卡片在浮窗里的位置，遮罩居中；测试用来断言尺寸。
    QRect cardRect() const;

protected:
    void paintEvent(QPaintEvent* event) override;
    void showEvent(QShowEvent* event) override;
    void resizeEvent(QResizeEvent* event) override;
    void mouseReleaseEvent(QMouseEvent* event) override;
    void keyPressEvent(QKeyEvent* event) override;

private:
    void placeCloseButton();
    void paintCard(QPainter& painter, const QRect& card);

    std::array<SideFleet, kSideCount> m_fleets;
    Side m_current = Side::Player1;
    ThemeButton* m_close = nullptr;
};

} // namespace ui
} // namespace bs

#endif // BS_UI_FLEETSTATUSDIALOG_H
