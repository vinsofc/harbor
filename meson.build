project('harbor', ['c', 'vala'],
  version: '0.1.0',
  meson_version: '>= 1.0.0',
)

app_id = 'io.github.vinsofc.Harbor'

gnome = import('gnome')

subdir('data')
subdir('src')

gnome.post_install(
  gtk_update_icon_cache: true,
  update_desktop_database: true,
)
