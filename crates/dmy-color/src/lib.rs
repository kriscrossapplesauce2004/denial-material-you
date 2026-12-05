//! Pure-Rust HCT + Material 3 DynamicScheme matching
//! `package:material_color_utilities` 0.13.0 byte-for-byte, plus Denial
//! obsidian app surfaces and harmonized 16-colour ANSI terminal palettes.

use std::collections::BTreeMap;

use dmy_proto::{ColorStyle, ContrastMode, PalettePayload, config::format_hex_rgb};
use material_colors::{
    blend::harmonize,
    color::Argb,
    dislike::fix_if_disliked,
    dynamic_color::{
        ContrastCurve, DynamicColor, DynamicScheme, MaterialDynamicColors, ToneDeltaPair,
        TonePolarity, Variant,
    },
    hct::Hct,
    palette::TonalPalette,
    scheme::variant::{
        SchemeExpressive, SchemeFidelity, SchemeFruitSalad, SchemeMonochrome, SchemeNeutral,
        SchemeRainbow, SchemeTonalSpot, SchemeVibrant,
    },
};

/// Converts `0xAARRGGBB` `u32` into `material_colors::color::Argb`.
#[inline]
pub fn u32_to_argb(value: u32) -> Argb {
    let opaque = value | 0xFF00_0000;
    Argb::new(
        ((opaque >> 24) & 0xFF) as u8,
        ((opaque >> 16) & 0xFF) as u8,
        ((opaque >> 8) & 0xFF) as u8,
        (opaque & 0xFF) as u8,
    )
}

/// Converts `material_colors::color::Argb` into `0xAARRGGBB` `u32`.
#[inline]
pub fn argb_to_u32(c: Argb) -> u32 {
    ((c.alpha as u32) << 24) | ((c.red as u32) << 16) | ((c.green as u32) << 8) | (c.blue as u32)
}

/// Denial obsidian app surface overrides (§4.1): deep warm obsidian/charcoal
/// grounded in `neutralPalette.tone(6)` (dark) or `tone(98)` (light).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ObsidianSurfaces {
    pub window_bg: u32,
    pub view_bg: u32,
    pub headerbar_bg: u32,
    pub card_bg: u32,
    pub popover_bg: u32,
}

/// Full Material 3 roles (matching Dart `MaterialYouTones`) + Denial obsidian
/// surfaces + harmonized 16-ANSI terminal palette.
#[derive(Debug, Clone, PartialEq)]
pub struct MaterialYouPalette {
    pub seed_argb: u32,
    pub style: ColorStyle,
    pub contrast: ContrastMode,
    pub dark: bool,

    pub primary: u32,
    pub on_primary: u32,
    pub primary_container: u32,
    pub on_primary_container: u32,
    pub primary_fixed: u32,
    pub primary_fixed_dim: u32,
    pub on_primary_fixed: u32,
    pub on_primary_fixed_variant: u32,

    pub secondary: u32,
    pub on_secondary: u32,
    pub secondary_container: u32,
    pub on_secondary_container: u32,
    pub secondary_fixed: u32,
    pub secondary_fixed_dim: u32,
    pub on_secondary_fixed: u32,
    pub on_secondary_fixed_variant: u32,

    pub tertiary: u32,
    pub on_tertiary: u32,
    pub tertiary_container: u32,
    pub on_tertiary_container: u32,
    pub tertiary_fixed: u32,
    pub tertiary_fixed_dim: u32,
    pub on_tertiary_fixed: u32,
    pub on_tertiary_fixed_variant: u32,

    pub error: u32,
    pub on_error: u32,
    pub error_container: u32,
    pub on_error_container: u32,

    pub surface: u32,
    pub surface_dim: u32,
    pub surface_bright: u32,
    pub surface_container_lowest: u32,
    pub surface_container_low: u32,
    pub surface_container: u32,
    pub surface_container_high: u32,
    pub surface_container_highest: u32,

    pub on_surface: u32,
    pub on_surface_variant: u32,
    pub outline: u32,
    pub outline_variant: u32,
    pub shadow: u32,
    pub scrim: u32,
    pub inverse_surface: u32,
    pub on_inverse_surface: u32,
    pub inverse_primary: u32,
    pub surface_tint: u32,

    pub obsidian: ObsidianSurfaces,
    pub ansi_16: [u32; 16],
}

impl MaterialYouPalette {
    /// Generates the full palette for `(seed_argb, style, dark, contrast)`.
    pub fn from_seed(
        seed_argb: u32,
        style: ColorStyle,
        dark: bool,
        contrast: ContrastMode,
    ) -> Self {
        Self::from_seed_level(seed_argb, style, dark, contrast, contrast.as_level())
    }

    /// Generates the palette with an explicit `contrast_level` in `-1.0..=1.0`.
    pub fn from_seed_level(
        seed_argb: u32,
        style: ColorStyle,
        dark: bool,
        contrast: ContrastMode,
        contrast_level: f64,
    ) -> Self {
        let opaque_seed = seed_argb | 0xFF00_0000;
        let source_hct = Hct::new(u32_to_argb(opaque_seed));
        let mut scheme: DynamicScheme = match style {
            ColorStyle::TonalSpot => {
                SchemeTonalSpot::new(source_hct, dark, Some(contrast_level)).scheme
            }
            ColorStyle::Vibrant => {
                let mut s = SchemeVibrant::new(source_hct, dark, Some(contrast_level)).scheme;
                // material_color_utilities 0.13.0 uses chroma 10.0 / 12.0 for Vibrant neutrals.
                s.neutral_palette = TonalPalette::of(source_hct.get_hue(), 10.0);
                s.neutral_variant_palette = TonalPalette::of(source_hct.get_hue(), 12.0);
                s
            }
            ColorStyle::Expressive => {
                SchemeExpressive::new(source_hct, dark, Some(contrast_level)).scheme
            }
            ColorStyle::Fidelity => {
                SchemeFidelity::new(source_hct, dark, Some(contrast_level)).scheme
            }
            ColorStyle::Neutral => {
                SchemeNeutral::new(source_hct, dark, Some(contrast_level)).scheme
            }
            ColorStyle::Monochrome => {
                SchemeMonochrome::new(source_hct, dark, Some(contrast_level)).scheme
            }
            ColorStyle::Rainbow => {
                SchemeRainbow::new(source_hct, dark, Some(contrast_level)).scheme
            }
            ColorStyle::FruitSalad => {
                SchemeFruitSalad::new(source_hct, dark, Some(contrast_level)).scheme
            }
        };
        let _ = &mut scheme;

        // material_color_utilities 0.13.0 updated secondaryContainer (monochrome)
        // and on*Container tones & contrast curves.
        fn is_fidelity(s: &DynamicScheme) -> bool {
            matches!(s.variant, Variant::Fidelity | Variant::Content)
        }
        fn is_monochrome(s: &DynamicScheme) -> bool {
            matches!(s.variant, Variant::Monochrome)
        }
        fn find_desired_chroma_by_tone(
            hue: f64,
            chroma: f64,
            tone: f64,
            by_decreasing_tone: bool,
        ) -> f64 {
            let mut answer = tone;
            let mut closest_to_chroma = Hct::from(hue, chroma, tone);
            if closest_to_chroma.get_chroma() < chroma {
                let mut chroma_peak = closest_to_chroma.get_chroma();
                while closest_to_chroma.get_chroma() < chroma {
                    answer += if by_decreasing_tone { -1.0 } else { 1.0 };
                    let potential = Hct::from(hue, chroma, answer);
                    if chroma_peak > potential.get_chroma() {
                        break;
                    }
                    if (potential.get_chroma() - chroma).abs() < 0.4 {
                        break;
                    }
                    let potential_delta = (potential.get_chroma() - chroma).abs();
                    let current_delta = (closest_to_chroma.get_chroma() - chroma).abs();
                    if potential_delta < current_delta {
                        closest_to_chroma = potential;
                    }
                    chroma_peak = chroma_peak.max(closest_to_chroma.get_chroma());
                }
            }
            answer
        }
        fn raw_secondary_container_tone(s: &DynamicScheme) -> f64 {
            let initial_tone = if s.is_dark { 30.0 } else { 90.0 };
            if is_monochrome(s) {
                return if s.is_dark { 30.0 } else { 85.0 };
            }
            if !is_fidelity(s) {
                return initial_tone;
            }
            find_desired_chroma_by_tone(
                s.secondary_palette.hue(),
                s.secondary_palette.chroma(),
                initial_tone,
                !s.is_dark,
            )
        }
        fn raw_tertiary_container_tone(s: &DynamicScheme) -> f64 {
            if is_monochrome(s) {
                return if s.is_dark { 60.0 } else { 49.0 };
            }
            if !is_fidelity(s) {
                return if s.is_dark { 30.0 } else { 90.0 };
            }
            let proposed = Hct::from(
                s.tertiary_palette.hue(),
                s.tertiary_palette.chroma(),
                s.source_color_hct.get_tone(),
            );
            fix_if_disliked(proposed).get_tone()
        }
        fn highest_surface(s: &DynamicScheme) -> DynamicColor {
            if s.is_dark {
                MaterialDynamicColors::surface_bright()
            } else {
                MaterialDynamicColors::surface_dim()
            }
        }
        fn secondary_container_dc(_: &DynamicScheme) -> DynamicColor {
            DynamicColor::new(
                "secondary_container",
                |s| &s.secondary_palette,
                raw_secondary_container_tone,
                true,
                Some(highest_surface),
                None,
                Some(ContrastCurve {
                    low: 1.0,
                    normal: 1.0,
                    medium: 3.0,
                    high: 4.5,
                }),
                Some(|s| {
                    ToneDeltaPair::new(
                        secondary_container_dc(s),
                        MaterialDynamicColors::secondary(),
                        10.0,
                        TonePolarity::Nearer,
                        false,
                    )
                }),
            )
        }

        fn y_from_lstar(lstar: f64) -> f64 {
            let fy = (lstar + 16.0) / 116.0;
            let kappa = 24389.0 / 27.0;
            let epsilon = 216.0 / 24389.0;
            let cube = fy * fy * fy;
            let xyz = if cube > epsilon {
                cube
            } else {
                (116.0 * fy - 16.0) / kappa
            };
            xyz * 100.0
        }
        fn lstar_from_y(y: f64) -> f64 {
            let e = 216.0 / 24389.0;
            let kappa = 24389.0 / 27.0;
            let y_norm = y / 100.0;
            let fy = if y_norm <= e {
                (kappa * y_norm + 16.0) / 116.0
            } else {
                y_norm.cbrt()
            };
            116.0 * fy - 16.0
        }
        fn ratio_of_ys(y1: f64, y2: f64) -> f64 {
            let lighter = y1.max(y2);
            let darker = if (lighter - y2).abs() < f64::EPSILON {
                y1
            } else {
                y2
            };
            (lighter + 5.0) / (darker + 5.0)
        }
        fn ratio_of_tones(t1: f64, t2: f64) -> f64 {
            ratio_of_ys(
                y_from_lstar(t1.clamp(0.0, 100.0)),
                y_from_lstar(t2.clamp(0.0, 100.0)),
            )
        }
        fn lighter_unsafe(tone: f64, ratio: f64) -> f64 {
            let tone = if (-1e-6..0.0).contains(&tone) {
                0.0
            } else {
                tone
            };
            if !(0.0..=100.0).contains(&tone) {
                return 100.0;
            }
            let dark_y = y_from_lstar(tone);
            let light_y = ratio * (dark_y + 5.0) - 5.0;
            if !(0.0..=100.0).contains(&light_y) {
                return 100.0;
            }
            let real_contrast = ratio_of_ys(light_y, dark_y);
            let delta = (real_contrast - ratio).abs();
            if real_contrast < ratio && delta > 0.04 {
                return 100.0;
            }
            let return_value = lstar_from_y(light_y) + 0.4;
            if !(0.0..=100.0).contains(&return_value) {
                return 100.0;
            }
            return_value
        }
        fn darker_unsafe(tone: f64, ratio: f64) -> f64 {
            let tone = if (-1e-6..0.0).contains(&tone) {
                0.0
            } else {
                tone
            };
            if !(0.0..=100.0).contains(&tone) {
                return 0.0;
            }
            let light_y = y_from_lstar(tone);
            let dark_y = ((light_y + 5.0) / ratio) - 5.0;
            if !(0.0..=100.0).contains(&dark_y) {
                return 0.0;
            }
            let real_contrast = ratio_of_ys(light_y, dark_y);
            let delta = (real_contrast - ratio).abs();
            if real_contrast < ratio && delta > 0.04 {
                return 0.0;
            }
            let return_value = lstar_from_y(dark_y) - 0.4;
            if !(0.0..=100.0).contains(&return_value) {
                return 0.0;
            }
            return_value
        }
        fn foreground_tone_013(bg_tone: f64, ratio: f64) -> f64 {
            let lighter_tone = lighter_unsafe(bg_tone, ratio);
            let darker_tone = darker_unsafe(bg_tone, ratio);
            let lighter_ratio = ratio_of_tones(lighter_tone, bg_tone);
            let darker_ratio = ratio_of_tones(darker_tone, bg_tone);
            let prefer_lighter = bg_tone.round() < 60.0;
            if prefer_lighter {
                let negligible = (lighter_ratio - darker_ratio).abs() < 0.1
                    && lighter_ratio < ratio
                    && darker_ratio < ratio;
                if lighter_ratio >= ratio || lighter_ratio >= darker_ratio || negligible {
                    lighter_tone
                } else {
                    darker_tone
                }
            } else if darker_ratio >= ratio || darker_ratio >= lighter_ratio {
                darker_tone
            } else {
                lighter_tone
            }
        }

        let resolve_on_container = |palette: &material_colors::palette::TonalPalette,
                                    initial_tone: f64,
                                    bg_dc: DynamicColor|
         -> u32 {
            let bg_tone = bg_dc.get_tone(&scheme);
            let desired = ContrastCurve {
                low: 3.0,
                normal: 4.5,
                medium: 7.0,
                high: 11.0,
            }
            .get(scheme.contrast_level);
            let mut answer = initial_tone;
            if ratio_of_tones(bg_tone, answer) < desired || scheme.contrast_level < 0.0 {
                answer = foreground_tone_013(bg_tone, desired);
            }
            let argb: Argb = Hct::from(palette.hue(), palette.chroma(), answer).into();
            argb_to_u32(argb)
        };

        let on_primary_container = resolve_on_container(
            &scheme.primary_palette,
            if is_fidelity(&scheme) {
                foreground_tone_013(scheme.source_color_hct.get_tone(), 4.5)
            } else if is_monochrome(&scheme) {
                if scheme.is_dark { 0.0 } else { 100.0 }
            } else if scheme.is_dark {
                90.0
            } else {
                30.0
            },
            MaterialDynamicColors::primary_container(),
        );

        let on_secondary_container = resolve_on_container(
            &scheme.secondary_palette,
            if is_monochrome(&scheme) {
                if scheme.is_dark { 90.0 } else { 10.0 }
            } else if !is_fidelity(&scheme) {
                if scheme.is_dark { 90.0 } else { 30.0 }
            } else {
                foreground_tone_013(raw_secondary_container_tone(&scheme), 4.5)
            },
            secondary_container_dc(&scheme),
        );

        let on_tertiary_container = resolve_on_container(
            &scheme.tertiary_palette,
            if is_monochrome(&scheme) {
                if scheme.is_dark { 0.0 } else { 100.0 }
            } else if !is_fidelity(&scheme) {
                if scheme.is_dark { 90.0 } else { 30.0 }
            } else {
                foreground_tone_013(raw_tertiary_container_tone(&scheme), 4.5)
            },
            MaterialDynamicColors::tertiary_container(),
        );

        let on_error_container = resolve_on_container(
            &scheme.error_palette,
            if is_monochrome(&scheme) {
                if scheme.is_dark { 90.0 } else { 10.0 }
            } else if scheme.is_dark {
                90.0
            } else {
                30.0
            },
            MaterialDynamicColors::error_container(),
        );

        let get = |mut dc: DynamicColor| -> u32 { argb_to_u32(dc.get_argb(&scheme)) };

        let mut neutral = scheme.neutral_palette;
        let obsidian = if dark {
            ObsidianSurfaces {
                window_bg: argb_to_u32(neutral.tone(6)),
                view_bg: argb_to_u32(neutral.tone(4)),
                headerbar_bg: argb_to_u32(neutral.tone(9)),
                card_bg: argb_to_u32(neutral.tone(11)),
                popover_bg: argb_to_u32(neutral.tone(13)),
            }
        } else {
            ObsidianSurfaces {
                window_bg: argb_to_u32(neutral.tone(98)),
                view_bg: argb_to_u32(neutral.tone(100)),
                headerbar_bg: argb_to_u32(neutral.tone(95)),
                card_bg: argb_to_u32(neutral.tone(94)),
                popover_bg: argb_to_u32(neutral.tone(96)),
            }
        };

        let ansi_16 = compute_harmonized_ansi_16(opaque_seed, &mut neutral, dark);

        Self {
            seed_argb: opaque_seed,
            style,
            contrast,
            dark,
            primary: get(MaterialDynamicColors::primary()),
            on_primary: get(MaterialDynamicColors::on_primary()),
            primary_container: get(MaterialDynamicColors::primary_container()),
            on_primary_container,
            primary_fixed: get(MaterialDynamicColors::primary_fixed()),
            primary_fixed_dim: get(MaterialDynamicColors::primary_fixed_dim()),
            on_primary_fixed: get(MaterialDynamicColors::on_primary_fixed()),
            on_primary_fixed_variant: get(MaterialDynamicColors::on_primary_fixed_variant()),
            secondary: get(MaterialDynamicColors::secondary()),
            on_secondary: get(MaterialDynamicColors::on_secondary()),
            secondary_container: get(secondary_container_dc(&scheme)),
            on_secondary_container,
            secondary_fixed: get(MaterialDynamicColors::secondary_fixed()),
            secondary_fixed_dim: get(MaterialDynamicColors::secondary_fixed_dim()),
            on_secondary_fixed: get(MaterialDynamicColors::on_secondary_fixed()),
            on_secondary_fixed_variant: get(MaterialDynamicColors::on_secondary_fixed_variant()),
            tertiary: get(MaterialDynamicColors::tertiary()),
            on_tertiary: get(MaterialDynamicColors::on_tertiary()),
            tertiary_container: get(MaterialDynamicColors::tertiary_container()),
            on_tertiary_container,
            tertiary_fixed: get(MaterialDynamicColors::tertiary_fixed()),
            tertiary_fixed_dim: get(MaterialDynamicColors::tertiary_fixed_dim()),
            on_tertiary_fixed: get(MaterialDynamicColors::on_tertiary_fixed()),
            on_tertiary_fixed_variant: get(MaterialDynamicColors::on_tertiary_fixed_variant()),
            error: get(MaterialDynamicColors::error()),
            on_error: get(MaterialDynamicColors::on_error()),
            error_container: get(MaterialDynamicColors::error_container()),
            on_error_container,
            surface: get(MaterialDynamicColors::surface()),
            surface_dim: get(MaterialDynamicColors::surface_dim()),
            surface_bright: get(MaterialDynamicColors::surface_bright()),
            surface_container_lowest: get(MaterialDynamicColors::surface_container_lowest()),
            surface_container_low: get(MaterialDynamicColors::surface_container_low()),
            surface_container: get(MaterialDynamicColors::surface_container()),
            surface_container_high: get(MaterialDynamicColors::surface_container_high()),
            surface_container_highest: get(MaterialDynamicColors::surface_container_highest()),
            on_surface: get(MaterialDynamicColors::on_surface()),
            on_surface_variant: get(MaterialDynamicColors::on_surface_variant()),
            outline: get(MaterialDynamicColors::outline()),
            outline_variant: get(MaterialDynamicColors::outline_variant()),
            shadow: get(MaterialDynamicColors::shadow()),
            scrim: get(MaterialDynamicColors::scrim()),
            inverse_surface: get(MaterialDynamicColors::inverse_surface()),
            on_inverse_surface: get(MaterialDynamicColors::inverse_on_surface()),
            inverse_primary: get(MaterialDynamicColors::inverse_primary()),
            surface_tint: get(MaterialDynamicColors::surface_tint()),
            obsidian,
            ansi_16,
        }
    }

    /// Exports all roles, obsidian surfaces, and ANSI-16 colors as an IPC `PalettePayload`.
    pub fn to_payload(&self) -> PalettePayload {
        let mut roles = BTreeMap::new();
        for (name, argb) in self.role_pairs() {
            roles.insert(name.to_string(), format_hex_rgb(argb));
        }
        let mut obsidian_surfaces = BTreeMap::new();
        obsidian_surfaces.insert(
            "window_bg".to_string(),
            format_hex_rgb(self.obsidian.window_bg),
        );
        obsidian_surfaces.insert("view_bg".to_string(), format_hex_rgb(self.obsidian.view_bg));
        obsidian_surfaces.insert(
            "headerbar_bg".to_string(),
            format_hex_rgb(self.obsidian.headerbar_bg),
        );
        obsidian_surfaces.insert("card_bg".to_string(), format_hex_rgb(self.obsidian.card_bg));
        obsidian_surfaces.insert(
            "popover_bg".to_string(),
            format_hex_rgb(self.obsidian.popover_bg),
        );

        PalettePayload {
            seed_hex: format_hex_rgb(self.seed_argb),
            style: self.style,
            contrast: self.contrast,
            dark: self.dark,
            roles,
            obsidian_surfaces,
            ansi_16: self.ansi_16.iter().copied().map(format_hex_rgb).collect(),
        }
    }

    /// Returns all 46 Material 3 role `(camelCaseName, argb)` pairs matching
    /// Dart `MaterialYouTones`.
    pub fn role_pairs(&self) -> [(&'static str, u32); 46] {
        [
            ("primary", self.primary),
            ("onPrimary", self.on_primary),
            ("primaryContainer", self.primary_container),
            ("onPrimaryContainer", self.on_primary_container),
            ("primaryFixed", self.primary_fixed),
            ("primaryFixedDim", self.primary_fixed_dim),
            ("onPrimaryFixed", self.on_primary_fixed),
            ("onPrimaryFixedVariant", self.on_primary_fixed_variant),
            ("secondary", self.secondary),
            ("onSecondary", self.on_secondary),
            ("secondaryContainer", self.secondary_container),
            ("onSecondaryContainer", self.on_secondary_container),
            ("secondaryFixed", self.secondary_fixed),
            ("secondaryFixedDim", self.secondary_fixed_dim),
            ("onSecondaryFixed", self.on_secondary_fixed),
            ("onSecondaryFixedVariant", self.on_secondary_fixed_variant),
            ("tertiary", self.tertiary),
            ("onTertiary", self.on_tertiary),
            ("tertiaryContainer", self.tertiary_container),
            ("onTertiaryContainer", self.on_tertiary_container),
            ("tertiaryFixed", self.tertiary_fixed),
            ("tertiaryFixedDim", self.tertiary_fixed_dim),
            ("onTertiaryFixed", self.on_tertiary_fixed),
            ("onTertiaryFixedVariant", self.on_tertiary_fixed_variant),
            ("error", self.error),
            ("onError", self.on_error),
            ("errorContainer", self.error_container),
            ("onErrorContainer", self.on_error_container),
            ("surface", self.surface),
            ("surfaceDim", self.surface_dim),
            ("surfaceBright", self.surface_bright),
            ("surfaceContainerLowest", self.surface_container_lowest),
            ("surfaceContainerLow", self.surface_container_low),
            ("surfaceContainer", self.surface_container),
            ("surfaceContainerHigh", self.surface_container_high),
            ("surfaceContainerHighest", self.surface_container_highest),
            ("onSurface", self.on_surface),
            ("onSurfaceVariant", self.on_surface_variant),
            ("outline", self.outline),
            ("outlineVariant", self.outline_variant),
            ("shadow", self.shadow),
            ("scrim", self.scrim),
            ("inverseSurface", self.inverse_surface),
            ("onInverseSurface", self.on_inverse_surface),
            ("inversePrimary", self.inverse_primary),
            ("surfaceTint", self.surface_tint),
        ]
    }

    /// Finds the nearest Material 3 role token name for an arbitrary ARGB color
    /// using sRGB Euclidean distance (used by `calc.rs` & Eyedropper).
    pub fn nearest_role(&self, argb: u32) -> &'static str {
        let r = ((argb >> 16) & 0xFF) as i32;
        let g = ((argb >> 8) & 0xFF) as i32;
        let b = (argb & 0xFF) as i32;
        let mut best_name = "primary";
        let mut best_dist = i64::MAX;
        for (name, role_argb) in self.role_pairs() {
            let dr = r - (((role_argb >> 16) & 0xFF) as i32);
            let dg = g - (((role_argb >> 8) & 0xFF) as i32);
            let db = b - ((role_argb & 0xFF) as i32);
            let dist = (dr * dr + dg * dg + db * db) as i64;
            if dist < best_dist {
                best_dist = dist;
                best_name = name;
            }
        }
        best_name
    }
}

/// Computes the harmonized 16-colour ANSI terminal palette (§4.1):
/// - Base HCT hues: Red (25°), Green (142°), Yellow (88°), Blue (258°),
///   Magenta (318°), Cyan (206°).
/// - Applies `Blend.harmonize` with at most 18% hue shift toward the seed.
/// - Locks HCT tones: 74 normal / 84 bright in dark mode; 38 normal / 28 bright
///   in light mode.
fn compute_harmonized_ansi_16(
    seed_argb: u32,
    neutral: &mut material_colors::palette::TonalPalette,
    dark: bool,
) -> [u32; 16] {
    let seed = u32_to_argb(seed_argb);
    let seed_hct = Hct::new(seed);
    let (normal_tone, bright_tone) = if dark { (74.0, 84.0) } else { (38.0, 28.0) };

    // Red, Green, Yellow, Blue, Magenta, Cyan
    let base_hues: [f64; 6] = [25.0, 142.0, 88.0, 258.0, 318.0, 206.0];
    let normal_chroma = 56.0;
    let bright_chroma = 66.0;

    let harmonize_hue = |base_hue: f64, chroma: f64, tone: f64| -> u32 {
        let base_argb: Argb = Hct::from(base_hue, chroma, tone).into();
        let m3_harm = harmonize(base_argb, seed);
        let harm_hct = Hct::new(m3_harm);
        // Cap hue shift at 18% of angular distance (max 15° * 0.36.. or 18% toward seed)
        let mut diff = seed_hct.get_hue() - base_hue;
        while diff > 180.0 {
            diff -= 360.0;
        }
        while diff < -180.0 {
            diff += 360.0;
        }
        let max_shift = (diff.abs() * 0.18).min(18.0);
        let mut actual_shift = harm_hct.get_hue() - base_hue;
        while actual_shift > 180.0 {
            actual_shift -= 360.0;
        }
        while actual_shift < -180.0 {
            actual_shift += 360.0;
        }
        let clamped_shift = actual_shift.clamp(-max_shift, max_shift);
        let final_hue = (base_hue + clamped_shift).rem_euclid(360.0);
        let locked: Argb = Hct::from(final_hue, chroma, tone).into();
        argb_to_u32(locked)
    };

    let (black, bright_black, white, bright_white) = if dark {
        (
            argb_to_u32(neutral.tone(12)),
            argb_to_u32(neutral.tone(36)),
            argb_to_u32(neutral.tone(86)),
            argb_to_u32(neutral.tone(96)),
        )
    } else {
        (
            argb_to_u32(neutral.tone(18)),
            argb_to_u32(neutral.tone(42)),
            argb_to_u32(neutral.tone(90)),
            argb_to_u32(neutral.tone(99)),
        )
    };

    [
        black,                                                   // 0 black
        harmonize_hue(base_hues[0], normal_chroma, normal_tone), // 1 red
        harmonize_hue(base_hues[1], normal_chroma, normal_tone), // 2 green
        harmonize_hue(base_hues[2], normal_chroma, normal_tone), // 3 yellow
        harmonize_hue(base_hues[3], normal_chroma, normal_tone), // 4 blue
        harmonize_hue(base_hues[4], normal_chroma, normal_tone), // 5 magenta
        harmonize_hue(base_hues[5], normal_chroma, normal_tone), // 6 cyan
        white,                                                   // 7 white
        bright_black,                                            // 8 bright black
        harmonize_hue(base_hues[0], bright_chroma, bright_tone), // 9 bright red
        harmonize_hue(base_hues[1], bright_chroma, bright_tone), // 10 bright green
        harmonize_hue(base_hues[2], bright_chroma, bright_tone), // 11 bright yellow
        harmonize_hue(base_hues[3], bright_chroma, bright_tone), // 12 bright blue
        harmonize_hue(base_hues[4], bright_chroma, bright_tone), // 13 bright magenta
        harmonize_hue(base_hues[5], bright_chroma, bright_tone), // 14 bright cyan
        bright_white,                                            // 15 bright white
    ]
}

/// Converts an ARGB color to `(L, C, H)` in OKLCH space.
pub fn argb_to_oklch(argb: u32) -> (f64, f64, f64) {
    let lin = |c: u8| -> f64 {
        let s = (c as f64) / 255.0;
        if s <= 0.04045 {
            s / 12.92
        } else {
            ((s + 0.055) / 1.055).powf(2.4)
        }
    };
    let r = lin(((argb >> 16) & 0xFF) as u8);
    let g = lin(((argb >> 8) & 0xFF) as u8);
    let b = lin((argb & 0xFF) as u8);

    let l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b).cbrt();
    let m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b).cbrt();
    let s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b).cbrt();

    let ok_l = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s;
    let ok_a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
    let ok_b = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;

    let c = (ok_a * ok_a + ok_b * ok_b).sqrt();
    let h = ok_b.atan2(ok_a).to_degrees().rem_euclid(360.0);
    (ok_l, c, h)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn generates_all_styles_and_obsidian_surfaces() {
        for style in ColorStyle::ALL {
            for dark in [true, false] {
                let p =
                    MaterialYouPalette::from_seed(0xFF8F_7FD8, style, dark, ContrastMode::Standard);
                assert_eq!(p.ansi_16.len(), 16);
                let payload = p.to_payload();
                assert_eq!(payload.roles.len(), 46);
                assert_eq!(payload.obsidian_surfaces.len(), 5);
                assert_eq!(payload.ansi_16.len(), 16);
            }
        }
    }
}
