#include "ui/MainWindow.h"
#include "ui/Theme.h"

#include <QApplication>
#include <QFont>
#include <QIcon>

int main(int argc, char* argv[])
{
    QApplication app(argc, argv);
    QApplication::setApplicationName(QStringLiteral("BattleShip"));

    // 窗口/任务栏图标：按尺寸逐档注册，避免 Qt 缩放糊掉像素边。
    QIcon appIcon;
    for (int size : {16, 24, 32, 48, 64, 128, 256}) {
        appIcon.addFile(QStringLiteral(":/icon/battleship-%1.png").arg(size), QSize(size, size));
    }
    QApplication::setWindowIcon(appIcon);

    // 统一字族，其余页面沿用系统给的默认字号，避免各处字形不一。
    QFont base = QApplication::font();
    base.setFamily(bs::ui::theme::sansFamily());
    QApplication::setFont(base);

    bs::ui::MainWindow window;
    window.show();

    return app.exec();
}
