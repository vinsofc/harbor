mod scanner;
mod window;

use adw::prelude::*;

fn main() {
    let application = adw::Application::builder()
        .application_id("io.github.vinsofc.Harbor")
        .build();

    application.connect_activate(|application| {
    		window::new(application);
    });

    application.run();
}
