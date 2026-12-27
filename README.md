<div align="center">
  <img src="data/icons/io.github.vinsofc.Harbor.svg" alt="Harbor Icon" width="128" height="128" />
  <h1>Harbor</h1>
  <p>Monitor your active local servers.</p>
</div>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="data/assets/dark-1.png">
    <source media="(prefers-color-scheme: dark)" srcset="data/assets/light-1.png">
    <img alt="Harbor screenshot" src="data/assets/dark-1.png" width="500">
  </picture>
  <picture>
  	<source media="(prefers-color-scheme: light)" srcset="data/assets/dark-2.png">
   <source media="(prefers-color-scheme: light)" srcset="data/assets/light-2.png">
   <img alt="Harbor screenshot" src="data/assets/dark-2.png" width="500">
  </picture>
</p>

## About

Harbor is a quiet, focused utility for inspecting active localhost ports on Linux.

## Installing

```bash
git clone https://github.com/vinsofc/harbor.git
cd harbor

meson setup builddir --prefix=/usr --buildtype=release
meson compile -C builddir

sudo meson install -C builddir
```