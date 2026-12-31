// SPDX-License-Identifier: GPL-2.0-or-later

#include <effect/effect.h>
#include <effect/effecthandler.h>
#include <effect/effectwindow.h>
#include <scene/outlinedborderitem.h>
#include <scene/windowitem.h>
#include <wayland/layershell_v1.h>
#include <wayland/surface.h>
#include <window.h>

#include <KColorScheme>
#include <KConfigWatcher>
#include <KSharedConfig>
#include <QPointer>

namespace KWin
{
class FocusOutline : public Effect
{
    Q_OBJECT

public:
    FocusOutline()
    {
        m_outline.setZ(1);
        connect(effects, &EffectsHandler::windowActivated, this, &FocusOutline::setWindow);
        connect(effects, &EffectsHandler::activeFullScreenEffectChanged, this, &FocusOutline::updateOutline);
        connect(effects, &EffectsHandler::screenLockingChanged, this, &FocusOutline::updateOutline);
        connect(m_palette.get(), &KConfigWatcher::configChanged, this, &FocusOutline::updateColor);
        updateColor();
        setWindow(effects->activeWindow());
    }

    bool blocksDirectScanout() const override
    {
        return false;
    }

private:
    void setWindow(EffectWindow *window)
    {
        m_outline.setParentItem(nullptr);
        if (m_window) {
            disconnect(m_window, nullptr, this, nullptr);
        }
        m_window = window ? window->window() : nullptr;
        if (m_window) {
            connect(m_window, &Window::closed, this, [this] { setWindow(nullptr); });
            connect(m_window, &Window::frameGeometryChanged, this, &FocusOutline::updateOutline);
            connect(m_window, &Window::maximizedChanged, this, &FocusOutline::updateOutline);
            connect(m_window, &Window::fullScreenChanged, this, &FocusOutline::updateOutline);
            connect(m_window, &Window::targetScaleChanged, this, &FocusOutline::updateOutline);
        }
        updateOutline();
    }

    void updateColor()
    {
        const KColorScheme scheme(QPalette::Active, KColorScheme::Window, m_palette->config());
        m_color = scheme.decoration(KColorScheme::FocusColor).color();
        updateOutline();
    }

    void updateOutline()
    {
        if (!m_window || m_window->isDeleted() || m_window->isInternal() || m_window->isUnmanaged()
            || m_window->isPopupWindow() || (!m_window->isNormalWindow() && !m_window->isDialog())
            || m_window->maximizeMode() != MaximizeRestore || m_window->isFullScreen()
            || effects->isScreenLocked() || effects->hasActiveFullScreenEffect()) {
            m_outline.setParentItem(nullptr);
            return;
        }

        // Shell surfaces such as KRunner already draw the Plasma dialog frame.
        if (const auto *surface = m_window->surface(); surface && surface->role() == LayerSurfaceV1Interface::role()) {
            m_outline.setParentItem(nullptr);
            return;
        }

        const BorderOutline outline(HAIRLINE_PIXELS / m_window->targetScale(), m_color);
        const RectF frame(QPointF(), m_window->frameGeometry().size());
        const RectF innerRect = outline.deflate(frame);
        if (innerRect.isEmpty()) {
            m_outline.setParentItem(nullptr);
            return;
        }

        // Paint above the client and decoration, but below other windows and popups.
        m_outline.setInnerRect(innerRect);
        m_outline.setOutline(outline);
        m_outline.setParentItem(m_window->windowItem()->windowContainer());
    }

    const KConfigWatcher::Ptr m_palette = KConfigWatcher::create(KSharedConfig::openConfig(QStringLiteral("kdeglobals")));
    QColor m_color;
    QPointer<Window> m_window;
    OutlinedBorderItem m_outline{{}, BorderOutline{}};
};
}

KWIN_EFFECT_FACTORY_SUPPORTED(KWin::FocusOutline, "metadata.json", return KWin::effects->isOpenGLCompositing();)

#include "focusoutline.moc"
