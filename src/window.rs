use adw::prelude::*;
use std::cell::RefCell;
use std::collections::HashSet;
use std::rc::Rc;

pub fn new(application: &adw::Application) {
    let application_window = adw::ApplicationWindow::builder()
        .application(application)
        .title("Harbor")
        .default_width(500)
        .default_height(700)
        .build();

    let toolbar_view = adw::ToolbarView::new();

    let top_header_bar = adw::HeaderBar::builder()
        .title_widget(&adw::WindowTitle::new("Harbor", ""))
        .build();

    let refresh_button = adw::gtk::Button::builder()
        .icon_name("view-refresh-symbolic")
        .build();

    let about_button = adw::gtk::Button::builder().icon_name("help-about-symbolic").build();

    top_header_bar.pack_start(&refresh_button);
    top_header_bar.pack_end(&about_button);

    toolbar_view.add_top_bar(&top_header_bar);

    let toast_overlay = adw::ToastOverlay::new();
    let content_clamp = adw::Clamp::builder().maximum_size(600).build();
    let content_scrolled_window = adw::gtk::ScrolledWindow::builder()
        .hscrollbar_policy(adw::gtk::PolicyType::Never)
        .build();

    let content_box = adw::gtk::Box::builder()
        .orientation(adw::gtk::Orientation::Vertical)
        .margin_start(24)
        .margin_top(24)
        .margin_end(24)
        .margin_bottom(24)
        .build();

    let hero_box = adw::gtk::Box::builder()
        .orientation(adw::gtk::Orientation::Vertical)
        .margin_start(76)
        .margin_top(76)
        .margin_end(76)
        .margin_bottom(76)
        .build();

    let active_localhosts_label = adw::gtk::Label::builder()
        .label("Running Localhosts")
        .css_classes(["dim-label", "caption"])
        .build();

    let active_localhost_count_label = adw::gtk::Label::builder()
        .label("-")
        .css_classes(["title-1", "numeric"])
        .build();

    hero_box.append(&active_localhosts_label);
    hero_box.append(&active_localhost_count_label);

    let list_box = adw::gtk::Box::builder()
        .orientation(adw::gtk::Orientation::Vertical)
        .build();

    let list_preferences_group = adw::PreferencesGroup::new();

    let current_rows: Rc<RefCell<Vec<adw::ExpanderRow>>> = Rc::new(RefCell::new(Vec::new()));

    let refresh_services = {
        let group = list_preferences_group.clone();
        let count_label = active_localhost_count_label.clone();
        let current_rows = current_rows.clone();

        Rc::new(move || {
            let mut expanded_ports = HashSet::new();
            for old_row in current_rows.borrow_mut().drain(..) {
                if old_row.is_expanded() {
                    if let Some(port_str) = old_row.title().strip_prefix("localhost:") {
                        expanded_ports.insert(port_str.to_string());
                    }
                }
                group.remove(&old_row);
            }

            let localhosts = crate::scanner::scan_active_services();
            count_label.set_label(&localhosts.len().to_string());

            for entry in localhosts {
                let port_str = entry.port.to_string();
                let list_expander_row = adw::ExpanderRow::builder()
                    .title("Localhost")
                    .expanded(expanded_ports.contains(&port_str))
                    .build();

                list_expander_row.add_suffix(
                    &adw::gtk::Label::builder()
                        .label(&port_str)
                        .css_classes(["heading"])
                        .build(),
                );

                let pid_action_row = adw::ActionRow::builder()
                    .title("PID")
                    .subtitle(entry.pid.to_string())
                    .css_classes(["property"])
                    .build();
                list_expander_row.add_row(&pid_action_row);

                let port_action_row = adw::ActionRow::builder()
                    .title("Port")
                    .subtitle(port_str)
                    .css_classes(["property"])
                    .build();
                list_expander_row.add_row(&port_action_row);

                let process_runtime_action_row = adw::ActionRow::builder()
                    .title("Runtime")
                    .subtitle(entry.runtime)
                    .css_classes(["property"])
                    .build();
                list_expander_row.add_row(&process_runtime_action_row);

                let process_command_action_row = adw::ActionRow::builder()
                    .title("Command")
                    .subtitle(entry.command)
                    .css_classes(["property"])
                    .build();
                list_expander_row.add_row(&process_command_action_row);

                let process_memory_action_row = adw::ActionRow::builder()
                    .title("Memory Usage")
                    .subtitle(format!(
                        "{:.2}",
                        byte_unit::Byte::from_u64(entry.memory)
                            .get_appropriate_unit(byte_unit::UnitType::Binary)
                    ))
                    .css_classes(["property"])
                    .build();
                list_expander_row.add_row(&process_memory_action_row);

                let process_uptime_action_row = adw::ActionRow::builder()
                    .title("Uptime")
                    .subtitle(
                        humantime::format_duration(std::time::Duration::from_secs(entry.uptime))
                            .to_string(),
                    )
                    .css_classes(["property"])
                    .build();
                list_expander_row.add_row(&process_uptime_action_row);

                let process_status_action_row = adw::ActionRow::builder()
                    .title("Status")
                    .subtitle(entry.status)
                    .css_classes(["property"])
                    .build();
                list_expander_row.add_row(&process_status_action_row);

                group.add(&list_expander_row);
                current_rows.borrow_mut().push(list_expander_row);
            }
        })
    };

    refresh_services();

    let refresh_for_button = refresh_services.clone();
    refresh_button.connect_clicked(move |_| {
        refresh_for_button();
    });

    let refresh_for_timer = refresh_services;
    adw::gtk::glib::timeout_add_seconds_local(10, move || {
        refresh_for_timer();
        adw::gtk::glib::ControlFlow::Continue
    });

    about_button.connect_clicked(move |_| {
    	let about_dailog = adw::AboutWindow::builder()
         .application_name("Harbor")
         .application_icon("io.github.vinsofc.Harbor")
         .developer_name("vinsofc")
         .version(env!("CARGO_PKG_VERSION"))
         .website("https://github.com/vinsofc/harbor")
         .issue_url("https://github.com/vinsofc/harbor/issues")
         .license_type(adw::gtk::License::Agpl30)
         .copyright("© 2026 vinsofc")
         .build();

     	about_dailog.present();
    });

    list_box.append(&list_preferences_group);

    content_box.append(&hero_box);
    content_box.append(&list_box);

    content_scrolled_window.set_child(Some(&content_box));
    content_clamp.set_child(Some(&content_scrolled_window));
    toast_overlay.set_child(Some(&content_clamp));
    toolbar_view.set_content(Some(&toast_overlay));

    application_window.set_content(Some(&toolbar_view));
    application_window.present();
}
