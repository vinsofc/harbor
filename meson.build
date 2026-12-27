project('harbor', 'rust',
  version: '0.1.0',
  meson_version: '>= 1.0.0',
)

app_id = 'io.github.vinsofc.Harbor'

dependency('gtk4', version: '>= 4.10')
dependency('libadwaita-1', version: '>= 1.4')

gnome = import('gnome')

subdir('data')
subdir('src')

gnome.post_install(
  gtk_update_icon_cache: true,
  update_desktop_database: true,
)
