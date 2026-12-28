#include <gtk/gtk.h>

static void
apply_palette(GSettings *appearance, const gchar *key, GtkCssProvider *provider)
{
    g_autofree gchar *scheme = g_settings_get_string(appearance, key);
    g_autoptr(GError) error = NULL;
    const gchar *css = g_str_equal(scheme, "prefer-dark") ? "@darkCss@" : "@lightCss@";

    if (!gtk_css_provider_load_from_path(provider, css, &error))
        g_warning("Catppuccin Copilot window: %s", error->message);
}

void
gtk_module_init(int *argc, char ***argv)
{
    /* The AppImage can pass GTK3_MODULES down to child processes. */
    if (g_strcmp0(g_get_prgname(), "github") != 0)
        return;

    GSettingsSchemaSource *source = g_settings_schema_source_get_default();
    g_autoptr(GSettingsSchema) schema = source
        ? g_settings_schema_source_lookup(source, "org.gnome.desktop.interface", TRUE)
        : NULL;
    if (!schema || !g_settings_schema_has_key(schema, "color-scheme")) {
        g_warning("Catppuccin Copilot window: GNOME color-scheme setting is unavailable");
        return;
    }

    GdkScreen *screen = gdk_screen_get_default();
    GSettings *appearance = g_settings_new_full(schema, NULL, NULL);
    g_autoptr(GtkCssProvider) provider = gtk_css_provider_new();

    /* GTK3 keeps its original user CSS in memory, so the live provider takes precedence. */
    gtk_style_context_add_provider_for_screen(screen, GTK_STYLE_PROVIDER(provider),
                                              GTK_STYLE_PROVIDER_PRIORITY_USER + 1);
    apply_palette(appearance, "color-scheme", provider);
    g_signal_connect_object(appearance, "changed::color-scheme",
                            G_CALLBACK(apply_palette), provider, 0);
    g_object_set_data_full(G_OBJECT(screen), "catppuccin-copilot-appearance",
                           appearance, g_object_unref);
}
