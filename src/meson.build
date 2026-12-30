gnome = import('gnome')

blueprints = custom_target('blueprints',
  input: files('ui/window.blp'),
  output: '.',
  command: [
    find_program('blueprint-compiler'),
    'batch-compile',
    '@OUTPUT@',
    '@CURRENT_SOURCE_DIR@',
    '@INPUT@',
  ],
)

resources = gnome.compile_resources(
  'harbor-resources',
  'harbor.gresource.xml',
  dependencies: blueprints,
)

sources = files(
  'main.vala',
  'window.vala',
  'scanner.vala',
)

dependencies = [
  dependency('glib-2.0'),
  dependency('gobject-2.0'),
  dependency('gtk4'),
  dependency('libadwaita-1'),
]

executable('harbor',
  sources,
  resources,
  dependencies: dependencies,
  vala_args: ['--pkg=posix'],
  install: true,
)
