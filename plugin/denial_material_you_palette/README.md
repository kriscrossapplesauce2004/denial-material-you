# `denial_material_you_palette`

Optional companion `@Provides(ShellPalette)` plugin package for **Denial Material You**.

## Why a separate package?

`plugin/denial_material_you` targets stock Denial `0.6.10+` plugin build kits so `denial-plugins apply` never breaks on stock releases. Once **Upstream PR 1 (`ShellPalette`)** is present in your Denial runtime, enabling `denial_material_you_palette` alongside `denial_material_you` tints Denial's core surfaces (Overview, Window Switcher, Lock screen, Polkit prompts, and mobile shade) with the live wallpaper Material You tonal palette.
