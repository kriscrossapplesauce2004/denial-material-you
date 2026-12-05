use std::collections::BTreeMap;

use dmy_color::MaterialYouPalette;
use dmy_proto::{ColorStyle, ContrastMode};
use serde::Deserialize;

#[derive(Debug, Deserialize)]
struct GoldenCase {
    seed: u32,
    style: String,
    contrast: String,
    dark: bool,
    roles: BTreeMap<String, u32>,
}

#[test]
fn zero_bit_delta_against_dart_material_color_utilities_0_13_0() {
    let raw = include_str!("dart_golden_100.json");
    let cases: Vec<GoldenCase> = serde_json::from_str(raw).expect("parse golden json");
    assert!(cases.len() >= 100, "expected >= 100 golden cases");

    let mut mismatches = Vec::new();
    for case in &cases {
        let style = ColorStyle::parse_flexible(&case.style).expect("valid style");
        let contrast = ContrastMode::parse_str(&case.contrast).expect("valid contrast");
        let palette = MaterialYouPalette::from_seed(case.seed, style, case.dark, contrast);

        for (role_name, actual) in palette.role_pairs() {
            let expected = *case
                .roles
                .get(role_name)
                .unwrap_or_else(|| panic!("missing role {role_name} in golden"));
            if actual != expected {
                mismatches.push(format!(
                    "seed=0x{:08X} style={:?} contrast={:?} dark={} role={}: rust=0x{:08X} dart=0x{:08X}",
                    case.seed, style, contrast, case.dark, role_name, actual, expected
                ));
            }
        }
    }

    assert!(
        mismatches.is_empty(),
        "found {} mismatches (first 10):\n{}",
        mismatches.len(),
        mismatches
            .into_iter()
            .take(10)
            .collect::<Vec<_>>()
            .join("\n")
    );
}
