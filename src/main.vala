int main (string[] args) {
    var application = new Adw.Application ("io.github.vinsofc.Harbor", ApplicationFlags.DEFAULT_FLAGS);

    application.activate.connect (() => {
        var window = application.active_window ?? new Harbor.ApplicationWindow (application);

        window.present ();
    });

    return application.run (args);
}
