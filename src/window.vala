namespace Harbor {
    [GtkTemplate (ui = "/io/github/vinsofc/Harbor/ui/window.ui")]
    public class ApplicationWindow : Adw.ApplicationWindow {
        [GtkChild]
        private unowned Gtk.Button refresh_button;
        [GtkChild]
        private unowned Gtk.Button about_button;
        [GtkChild]
        private unowned Gtk.Stack content_stack;
        [GtkChild]
        private unowned Gtk.Label active_servers_count_label;
        [GtkChild]
        private unowned Adw.PreferencesGroup list_preferences_group;

        private GLib.GenericArray<Adw.ExpanderRow> current_rows;

        public ApplicationWindow (Adw.Application app) {
            Object (application: app);
        }

        construct {
            current_rows = new GLib.GenericArray<Adw.ExpanderRow> ();

            refresh_button.clicked.connect (() => {
                refresh_services ();
            });

            about_button.clicked.connect (() => {
                var about = new Adw.AboutDialog () {
                    application_name = "Harbor",
                    application_icon = "io.github.vinsofc.Harbor",
                    developer_name = "vinsofc",
                    version = "0.1.0",
                    website = "https://github.com/vinsofc/harbor",
                    issue_url = "https://github.com/vinsofc/harbor/issues",
                    license_type = Gtk.License.AGPL_3_0,
                    copyright = "© 2026 vinsofc"
                };
                about.present (this);
            });

            refresh_services ();

            GLib.Timeout.add_seconds (10, () => {
                refresh_services ();
                return GLib.Source.CONTINUE;
            });
        }

        private void refresh_services () {
            var expanded_ports = new GLib.HashTable<string, bool> (str_hash, str_equal);
            for (uint i = 0; i < current_rows.length; i++) {
                var old_row = current_rows[i];
                if (old_row.expanded) {
                    var port_obj = old_row.get_data<string> ("port");
                    if (port_obj != null) {
                        expanded_ports.insert (port_obj, true);
                    }
                }
                list_preferences_group.remove (old_row);
            }
            current_rows.length = 0;

            var localhosts = Scanner.scan_active_services ();
            active_servers_count_label.label = localhosts.length.to_string ();

            if (localhosts.length == 0) {
                content_stack.visible_child_name = "inactive";
                return;
            }

            content_stack.visible_child_name = "active";

            for (uint i = 0; i < localhosts.length; i++) {
                var entry = localhosts[i];
                string port_str = entry.port.to_string ();

                var expander = new Adw.ExpanderRow () {
                    title = port_str,
                };

                expander.add_row (create_property_row ("PID", entry.pid.to_string ()));
                expander.add_row (create_property_row ("Port", port_str));
                expander.add_row (create_property_row ("Runtime", entry.runtime));
                expander.add_row (create_property_row ("Command", entry.command));
                expander.add_row (create_property_row ("Memory Usage", format_bytes (entry.memory)));
                expander.add_row (create_property_row ("Uptime", format_uptime (entry.uptime)));
                expander.add_row (create_property_row ("Status", entry.status));

                list_preferences_group.add (expander);
                current_rows.add (expander);
            }
        }

        private Adw.ActionRow create_property_row (string title, string subtitle) {
            var row = new Adw.ActionRow () {
                title = title,
                subtitle = subtitle
            };
            row.add_css_class ("property");
            return row;
        }

        private string format_bytes (uint64 bytes) {
            double value = (double) bytes;
            string[] units = { "B", "KiB", "MiB", "GiB", "TiB" };
            int unit_index = 0;

            while (value >= 1024.0 && unit_index < units.length - 1) {
                value /= 1024.0;
                unit_index++;
            }

            return "%.2f %s".printf (value, units[unit_index]);
        }

        private string format_uptime (uint64 seconds) {
            uint64 days = seconds / 86400;
            uint64 hours = (seconds % 86400) / 3600;
            uint64 minutes = (seconds % 3600) / 60;
            uint64 secs = seconds % 60;

            if (days > 0) {
                return @"$(days)d $(hours)h $(minutes)m";
            } else if (hours > 0) {
                return @"$(hours)h $(minutes)m $(secs)s";
            } else if (minutes > 0) {
                return @"$(minutes)m $(secs)s";
            }
            return @"$(secs)s";
        }
    }
}
