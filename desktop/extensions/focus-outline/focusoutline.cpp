// SPDX-License-Identifier: GPL-2.0-or-later

#include <effect/effect.h>
#include <effect/effecthandler.h>
#include <effect/effectwindow.h>
#include <scene/outlinedborderitem.h>
#include <scene/surfaceitem.h>
#include <scene/windowitem.h>
#include <wayland/layershell_v1.h>
#include <wayland/surface.h>
#include <window.h>

#include <KColorScheme>
#include <KConfigWatcher>
#include <KSharedConfig>

#include <algorithm>
#include <map>

namespace KWin
{
class FocusOutline : public Effect
{
    Q_OBJECT

public:
    FocusOutline()
    {
        connect(effects, &EffectsHandler::windowAdded, this, &FocusOutline::watchWindow);
        connect(effects, &EffectsHandler::activeFullScreenEffectChanged, this, &FocusOutline::updateOutlines);
        connect(effects, &EffectsHandler::screenLockingChanged, this, &FocusOutline::updateOutlines);
        connect(m_palette.get(), &KConfigWatcher::configChanged, this, &FocusOutline::updateColor);
        updateColor();
        for (auto *window : effects->stackingOrder()) {
            watchWindow(window);
        }
    }

    bool blocksDirectScanout() const override
    {
        return false;
    }

private:
    void watchWindow(EffectWindow *effectWindow)
    {
        auto *window = effectWindow->window();
        if (window->isDeleted()) {
            return;
        }
        auto [entry, added] = m_outlines.try_emplace(window, RectF{}, BorderOutline{});
        if (!added) {
            return;
        }
        entry->second.setZ(-1);
        const auto update = [this, window] { updateOutline(window, m_outlines.at(window)); };
        if (const auto *surface = window->surface(); surface && effectWindow->isWaylandClient()) {
            // The scene's earlier listener has already updated the child items.
            connect(surface, &SurfaceInterface::childSubSurfacesChanged, &entry->second, update);
        }
        connect(window, &Window::closed, this, [this, window] {
            disconnect(window, nullptr, this, nullptr);
            m_outlines.erase(window);
        });
        connect(window, &Window::activeChanged, this, update);
        connect(window, &Window::frameGeometryChanged, this, update);
        connect(window, &Window::borderRadiusChanged, this, update);
        connect(window, &Window::decorationChanged, this, update);
        connect(window, &Window::surfaceChanged, this, update);
        connect(window, &Window::readyForPaintingChanged, this, update);
        connect(window, &Window::minimizedChanged, this, update);
        connect(window, &Window::maximizedChanged, this, update);
        connect(window, &Window::fullScreenChanged, this, update);
        connect(window, &Window::targetScaleChanged, this, update);
        update();
    }

    void updateColor()
    {
        const KColorScheme button(QPalette::Active, KColorScheme::Button, m_palette->config());
        const KColorScheme window(QPalette::Active, KColorScheme::Window, m_palette->config());
        m_neutral = button.background(KColorScheme::NormalBackground).color();
        m_accent = window.decoration(KColorScheme::FocusColor).color();
        updateOutlines();
    }

    void updateOutlines()
    {
        for (auto &[window, outline] : m_outlines) {
            updateOutline(window, outline);
        }
    }

    void updateOutline(Window *window, OutlinedBorderItem &outline)
    {
        const auto detach = [&outline] {
            outline.setParentItem(nullptr);
            outline.setCornerSource(nullptr);
        };
        if (!window->readyForPainting() || window->isDeleted() || window->isInternal() || window->isUnmanaged()
            || window->isPopupWindow() || (!window->isNormalWindow() && !window->isDialog())
            || window->isMinimized() || window->maximizeMode() != MaximizeRestore || window->isFullScreen()
            || effects->isScreenLocked() || effects->hasActiveFullScreenEffect()) {
            detach();
            return;
        }

        // Shell surfaces such as KRunner already draw the Plasma dialog frame.
        if (const auto *surface = window->surface(); surface && surface->role() == LayerSurfaceV1Interface::role()) {
            detach();
            return;
        }

        auto *windowItem = window->windowItem();
        const RectF frame(QPointF(), window->frameGeometry().size());
        if (!windowItem || frame.isEmpty()) {
            detach();
            return;
        }

        const bool decorated = window->isDecorated();
        auto *cornerSource = decorated ? nullptr : windowItem->surfaceItem();
        // The root texture does not describe the composed corners of a subsurface tree.
        if (cornerSource && window->effectWindow()->isWaylandClient() && !cornerSource->childItems().isEmpty()) {
            detach();
            return;
        }

        const bool active = window->isActive();
        const BorderRadius radii = decorated ? window->borderRadius() : BorderRadius{};
        const qreal limit = std::min(frame.width(), frame.height()) / 2;
        const auto radius = [limit](qreal value) { return std::min(value, limit); };
        const BorderRadius clipped(radius(radii.topLeft()), radius(radii.topRight()),
                                   radius(radii.bottomRight()), radius(radii.bottomLeft()));
        const qreal pixel = 1 / window->targetScale();
        outline.setOutline(BorderOutline(HAIRLINE_PIXELS * pixel, active ? m_accent : m_neutral, clipped));
        outline.setCornerSource(cornerSource);
        outline.setInnerRect(frame);
        outline.setParentItem(windowItem->windowContainer());
    }

    const KConfigWatcher::Ptr m_palette = KConfigWatcher::create(KSharedConfig::openConfig(QStringLiteral("kdeglobals")));
    QColor m_neutral;
    QColor m_accent;
    std::map<Window *, OutlinedBorderItem> m_outlines;
};
}

KWIN_EFFECT_FACTORY_SUPPORTED(KWin::FocusOutline, "metadata.json", return KWin::effects->isOpenGLCompositing();)

#include "focusoutline.moc"
