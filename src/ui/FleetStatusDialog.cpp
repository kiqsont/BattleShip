#include "ui/FleetStatusDialog.h"

#include "core/Rules.h"
#include "ui/GameControls.h"
#include "ui/Pixmaps.h"
#include "ui/Theme.h"

#include <QFontMetricsF>
#include <QKeyEvent>
#include <QMouseEvent>
#include <QPainter>
#include <QPainterPath>
#include <QResizeEvent>
#include <QShowEvent>

namespace bs {
namespace ui {
namespace {

constexpr int kPadX = 24;      ///< 卡片左右内边距
constexpr int kPadTop = 20;    ///< 标题之上
constexpr int kPadBottom = 16; ///< 页脚之下
constexpr int kContentWidth = FleetStatusDialog::kCardWidth - 2 * kPadX;

constexpr int kTitleHeight = 26;
constexpr int kCapsTop = 27;
constexpr int kTitleRuleY = 50;
constexpr int kHeadTop = 56;
constexpr int kHeadHeight = 24;
constexpr int kRowsTop = kHeadTop + kHeadHeight; // 80
constexpr int kRowHeight = 40;
constexpr int kSummaryTop = kRowsTop + 4 * kRowHeight; // 240
constexpr int kContentHeight = kSummaryTop + 46;       // 286

constexpr int kFooterRuleY = kContentHeight + 14;      // 300
constexpr int kCloseWidth = 64;
constexpr int kCloseHeight = 30;

// 表格三列：舰型 / Player 1 / Player 2
constexpr int kColumn1 = 0;
constexpr int kColumn2 = 146;
constexpr int kColumn3 = 259;

// 舰体条码：一格 7×14，格间 1px，舰与舰之间 6px
constexpr int kPipWidth = 7;
constexpr int kPipHeight = 14;
constexpr int kPipGap = 1;
constexpr int kShipGap = 6;

const QColor kLineStrong(0x16, 0x13, 0x0f, 66);  ///< 26% 墨：分区线
const QColor kLineSoft(0x16, 0x13, 0x0f, 31);    ///< 12% 墨：行线
const QColor kMask(0x16, 0x13, 0x0f, 115);       ///< 45% 墨：战场遮罩
const QColor kCardBorder(0x16, 0x13, 0x0f, 82);
const QColor kPipEdge(0x16, 0x13, 0x0f, 148);

/// 一艘舰的条码：实心格＝命中，整艘画一道朱红斜杠＝沉没。
void drawShip(QPainter& painter, int x, int y, int length, int hits)
{
    const bool sunk = length > 0 && hits >= length;
    if (sunk)
        painter.setOpacity(0.55);

    for (int i = 0; i < length; ++i) {
        const QRectF pip(x + i * (kPipWidth + kPipGap), y, kPipWidth, kPipHeight);
        if (i < hits) {
            painter.setPen(QPen(theme::ink(), 1));
            painter.setBrush(theme::ink());
        } else {
            painter.setPen(QPen(kPipEdge, 1));
            painter.setBrush(Qt::NoBrush);
        }
        painter.drawRoundedRect(pip.adjusted(0.5, 0.5, -0.5, -0.5), 1.5, 1.5);
    }

    painter.setOpacity(1.0);

    if (sunk) {
        const qreal span = length * (kPipWidth + kPipGap) - kPipGap;
        painter.save();
        painter.translate(x + span / 2.0, y + kPipHeight / 2.0);
        painter.rotate(-18);
        painter.setPen(QPen(theme::sealRed(), 2, Qt::SolidLine, Qt::RoundCap));
        painter.drawLine(QPointF(-span / 2.0 - 3, 0), QPointF(span / 2.0 + 3, 0));
        painter.restore();
    }
}

/// 一整个舰种的条码行：同型舰横向排开。
void drawShipGroup(QPainter& painter, int x, int y, const std::vector<ShipLine>& ships)
{
    int offset = 0;
    for (const ShipLine& ship : ships) {
        drawShip(painter, x + offset, y, ship.length, ship.hits);
        offset += ship.length * (kPipWidth + kPipGap) - kPipGap + kShipGap;
    }
}

QString fleetLine(ShipType type, int count)
{
    return QStringLiteral("%1 格 × %2").arg(lengthOf(type)).arg(count);
}

} // namespace

FleetStatusDialog::FleetStatusDialog(const GameSession& session, QWidget* parent)
    : QDialog(parent)
    , m_fleets{summarize(session.board(Side::Player1)), summarize(session.board(Side::Player2))}
    , m_current(session.currentSide())
{
    setObjectName(QStringLiteral("fleetStatusDialog"));
    // 无边框 + 半透明：遮罩与卡片都自己画，边框交给系统会多一层描边。
    setWindowFlags(Qt::Dialog | Qt::FramelessWindowHint);
    setAttribute(Qt::WA_TranslucentBackground, true);
    setModal(true);

    m_close = new ThemeButton(QStringLiteral("关闭"), this);
    m_close->setObjectName(QStringLiteral("fleetCloseButton"));
    m_close->setFixedSize(kCloseWidth, kCloseHeight);
    // 打开时不该有一圈朱红焦点描边抢镜头；Esc 仍然交给对话框自己处理。
    m_close->setFocusPolicy(Qt::NoFocus);
    connect(m_close, &ThemeButton::clicked, this, &QDialog::close);

    resize(parent ? parent->size() : QSize(kCardWidth + 240, 560));
    placeCloseButton();
}

QRect FleetStatusDialog::cardRect() const
{
    const int x = (width() - kCardWidth) / 2;
    const int y = (height() - kCardHeight) / 2;
    return QRect(qMax(0, x), qMax(0, y), kCardWidth, kCardHeight);
}

void FleetStatusDialog::placeCloseButton()
{
    if (!m_close)
        return;

    const QRect card = cardRect();
    const int x = card.x() + card.width() - kPadX - kCloseWidth;
    const int y = card.y() + kCardHeight - kPadBottom - kCloseHeight;
    m_close->move(x, y);
}

void FleetStatusDialog::paintEvent(QPaintEvent*)
{
    QPainter painter(this);
    painter.setRenderHint(QPainter::Antialiasing, true);

    // 战场压暗一层，卡片才站得住；没有阴影，靠明度差分层（与全站一致）。
    painter.fillRect(rect(), kMask);

    const QRect card = cardRect();
    QPainterPath shape;
    shape.addRoundedRect(QRectF(card), 6, 6);

    painter.save();
    painter.setClipPath(shape);
    theme::paintPaper(painter, card);
    painter.restore();

    painter.setBrush(Qt::NoBrush);
    painter.setPen(QPen(kCardBorder, 1));
    painter.drawRoundedRect(QRectF(card).adjusted(0.5, 0.5, -0.5, -0.5), 6, 6);

    paintCard(painter, card);
}

void FleetStatusDialog::paintCard(QPainter& painter, const QRect& card)
{
    const int x0 = card.x() + kPadX;
    const int y0 = card.y() + kPadTop;
    auto box = [&](int x, int y, int w, int h) { return QRect(x0 + x, y0 + y, w, h); };
    auto rule = [&](int y, const QColor& color) {
        painter.setPen(QPen(color, 1));
        const int lineY = y0 + y;
        painter.drawLine(QPointF(x0, lineY + 0.5), QPointF(x0 + kContentWidth, lineY + 0.5));
    };

    // ---- 标题 ----
    theme::drawHeavyText(painter, box(kColumn1, 0, 260, kTitleHeight), QStringLiteral("对局态势"),
                         theme::displayFont(22), theme::ink(), 0.7);
    theme::drawHeavyText(painter, box(kColumn1, kCapsTop, 240, 14), QStringLiteral("FLEET STATUS"),
                         theme::capsFont(10), theme::muted(), 0.3);

    const QFont turnFont = theme::monoFont(11);
    const QString turn = sideTitle(m_current).toUpper() + QStringLiteral(" 行动中");
    const QRect turnBox = box(kColumn1, 6, kContentWidth - 12, 16);
    theme::drawHeavyText(painter, turnBox, turn, turnFont, theme::sealRed(), 0.3,
                         Qt::AlignRight | Qt::AlignVCenter);
    const qreal turnWidth = QFontMetricsF(turnFont).horizontalAdvance(turn);
    painter.setPen(Qt::NoPen);
    painter.setBrush(theme::sealRed());
    painter.drawEllipse(QPointF(turnBox.right() - turnWidth - 10, turnBox.center().y() + 0.5), 3, 3);

    rule(kTitleRuleY, kLineStrong);

    // ---- 表头 ----
    theme::drawHeavyText(painter, box(kColumn1, kHeadTop, 100, kHeadHeight), QStringLiteral("舰型"),
                         theme::capsFont(10), theme::muted(), 0.3);
    theme::drawHeavyText(painter, box(kColumn2 + 12, kHeadTop, 110, kHeadHeight),
                         QStringLiteral("PLAYER 1"), theme::capsFont(10), theme::muted(), 0.3);
    theme::drawHeavyText(painter, box(kColumn3 + 12, kHeadTop, 110, kHeadHeight),
                         QStringLiteral("PLAYER 2"), theme::capsFont(10), theme::muted(), 0.3);
    rule(kRowsTop, kLineStrong);

    // 两列之间的细分隔线，让双方数据各归各位
    painter.setPen(QPen(kLineSoft, 1));
    for (int column : {kColumn2, kColumn3}) {
        const qreal lineX = x0 + column + 0.5;
        painter.drawLine(QPointF(lineX, y0 + kRowsTop), QPointF(lineX, y0 + kSummaryTop));
    }

    // ---- 四行舰体 ----
    for (int row = 0; row < kShipTypeCount; ++row) {
        const ShipType type = kAllShipTypes[static_cast<std::size_t>(row)];
        const int rowTop = kRowsTop + row * kRowHeight;

        const QRect badge(box(kColumn1, rowTop + 8, 24, 24));
        painter.drawPixmap(badge, pixmaps::shipIcon(type).scaled(badge.size(), Qt::IgnoreAspectRatio,
                                                                Qt::SmoothTransformation));
        painter.setBrush(Qt::NoBrush);
        painter.setPen(QPen(kCardBorder, 1));
        painter.drawRoundedRect(QRectF(badge).adjusted(0.5, 0.5, -0.5, -0.5), 2, 2);

        theme::drawHeavyText(painter, box(32, rowTop + 4, 112, 18), shipTypeName(type),
                             theme::bodyFont(13, QFont::DemiBold), theme::ink(), 0.4);
        theme::drawHeavyText(painter, box(32, rowTop + 21, 112, 14), fleetLine(type, rules::initialCount(type)),
                             theme::monoFont(10), theme::muted(), 0.3);

        for (int side = 0; side < kSideCount; ++side) {
            std::vector<ShipLine> ofSide;
            for (const ShipLine& ship : m_fleets[static_cast<std::size_t>(side)].ships) {
                if (ship.type == type)
                    ofSide.push_back(ship);
            }
            const int column = side == 0 ? kColumn2 : kColumn3;
            drawShipGroup(painter, x0 + column + 12, y0 + rowTop + 13, ofSide);
        }

        rule(rowTop + kRowHeight, row == kShipTypeCount - 1 ? kLineStrong : kLineSoft);
    }

    // ---- 每方汇总 ----
    theme::drawHeavyText(painter, box(kColumn1, kSummaryTop + 10, 90, 14), QStringLiteral("剩余舰"),
                         theme::bodyFont(11), theme::muted(), 0.3);

    for (int side = 0; side < kSideCount; ++side) {
        const SideFleet& fleet = m_fleets[static_cast<std::size_t>(side)];
        const int column = side == 0 ? kColumn2 : kColumn3;

        const QFont bigFont = theme::monoFont(19);
        const QString remaining = QString::number(fleet.remaining);
        theme::drawHeavyText(painter, box(column + 12, kSummaryTop + 2, 60, 26), remaining, bigFont,
                             theme::ink(), 0.5);
        const qreal bigWidth = QFontMetricsF(bigFont).horizontalAdvance(remaining);
        theme::drawHeavyText(painter,
                             box(qRound(column + 12 + bigWidth) + 1, kSummaryTop + 8, 40, 16),
                             QStringLiteral("/%1").arg(fleet.total), theme::monoFont(12),
                             theme::muted(), 0.3);

        theme::drawHeavyText(painter,
                             box(column + 12, kSummaryTop + 30, 130, 14),
                             QStringLiteral("已沉 %1 · 中弹 %2 格").arg(fleet.sunk).arg(fleet.hitCells),
                             theme::bodyFont(10), theme::muted(), 0.3);
    }

    // ---- 页脚 ----
    rule(kFooterRuleY, kLineStrong);
    theme::drawHeavyText(
        painter, box(kColumn1, kFooterRuleY + 13, kContentWidth - kCloseWidth - 16, kCloseHeight),
        QStringLiteral("只读 · 不显示未命中格位"), theme::bodyFont(10), theme::muted(), 0.3,
        Qt::AlignLeft | Qt::AlignVCenter);
}

void FleetStatusDialog::showEvent(QShowEvent* event)
{
    QDialog::showEvent(event);

    // 铺满父窗口：遮罩盖住整块对战区，点棋盘就不会"穿透"到浮窗下面。
    if (QWidget* host = parentWidget()) {
        if (host->isVisible()) {
            resize(host->size());
            move(host->mapToGlobal(QPoint(0, 0)));
        }
        placeCloseButton();
    }
}

void FleetStatusDialog::resizeEvent(QResizeEvent* event)
{
    QDialog::resizeEvent(event);
    placeCloseButton();
}

void FleetStatusDialog::mouseReleaseEvent(QMouseEvent* event)
{
    // 点卡片外面（遮罩）即关闭，和行为预告一致。
    if (!cardRect().contains(event->pos())) {
        close();
        return;
    }
    QDialog::mouseReleaseEvent(event);
}

void FleetStatusDialog::keyPressEvent(QKeyEvent* event)
{
    if (event->key() == Qt::Key_Escape) {
        close();
        return;
    }
    QDialog::keyPressEvent(event);
}

} // namespace ui
} // namespace bs
