#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));

  gtk_window_set_title(window, "Amethyst Reminder");
  // A GTK titlebar retains native compositor drags, double click, edge resize
  // and window menus on Wayland as well as X11.
  GtkWidget* bar = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
  gtk_widget_set_name(bar, "amethyst-caption");
  GtkWidget* spacer = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
  gtk_box_pack_start(GTK_BOX(bar), spacer, TRUE, TRUE, 0);
  auto button = [bar](const char* icon, const char* hint) {
    GtkWidget* item = gtk_button_new_from_icon_name(icon, GTK_ICON_SIZE_MENU);
    gtk_widget_set_tooltip_text(item, hint);
    gtk_widget_set_size_request(item, 46, 32);
    gtk_box_pack_start(GTK_BOX(bar), item, FALSE, FALSE, 0);
    return item;
  };
  GtkWidget* pin = gtk_toggle_button_new();
  gtk_button_set_image(GTK_BUTTON(pin), gtk_image_new_from_icon_name(
      "view-pin-symbolic", GTK_ICON_SIZE_MENU));
  gtk_widget_set_tooltip_text(pin, "Поверх окон");
  gtk_widget_set_size_request(pin, 40, 32);
  gtk_box_pack_start(GTK_BOX(bar), pin, FALSE, FALSE, 0);
  g_signal_connect(pin, "toggled", G_CALLBACK(+[](GtkToggleButton* btn, gpointer data) {
    gtk_window_set_keep_above(GTK_WINDOW(data), gtk_toggle_button_get_active(btn));
  }), window);
  GtkWidget* minimize = button("window-minimize-symbolic", "Свернуть");
  GtkWidget* maximize = button("window-maximize-symbolic", "Развернуть");
  GtkWidget* close = button("window-close-symbolic", "Закрыть");
  gtk_widget_set_name(close, "amethyst-close");
  g_signal_connect_swapped(minimize, "clicked", G_CALLBACK(gtk_window_iconify), window);
  g_signal_connect_swapped(close, "clicked", G_CALLBACK(gtk_window_close), window);
  g_signal_connect(maximize, "clicked", G_CALLBACK(+[](GtkButton*, gpointer data) {
    GtkWindow* win = GTK_WINDOW(data);
    if (gtk_window_is_maximized(win)) gtk_window_unmaximize(win);
    else gtk_window_maximize(win);
  }), window);
  g_signal_connect(window, "notify::is-maximized", G_CALLBACK(+[](GObject* obj, GParamSpec*, gpointer data) {
    bool full = gtk_window_is_maximized(GTK_WINDOW(obj));
    gtk_widget_set_tooltip_text(GTK_WIDGET(data), full ? "Восстановить" : "Развернуть");
    gtk_button_set_image(GTK_BUTTON(data), gtk_image_new_from_icon_name(
        full ? "window-restore-symbolic" : "window-maximize-symbolic", GTK_ICON_SIZE_MENU));
  }), maximize);
  g_autoptr(GtkCssProvider) css = gtk_css_provider_new();
  gtk_css_provider_load_from_data(css,
    "#amethyst-caption { background: #101011; padding: 0; border: 0; border-bottom: 1px solid #303032; }"
    "#amethyst-caption button { background: transparent; padding: 0; margin: 0; color: #eeeeef; border: 0; border-radius: 0; box-shadow: none; min-height: 0; min-width: 0; }"
    "#amethyst-caption button:hover, #amethyst-caption button:checked { background: #38383c; }"
    "#amethyst-caption #amethyst-close:hover { background: #c42b38; }", -1, nullptr);
  gtk_style_context_add_provider_for_screen(gtk_window_get_screen(window),
      GTK_STYLE_PROVIDER(css), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);
  gtk_window_set_titlebar(window, bar);
  gtk_widget_show_all(bar);

  gtk_window_set_default_size(window, 1280, 720);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
