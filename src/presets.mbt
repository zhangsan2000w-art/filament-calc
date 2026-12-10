///|
/// Standard 1.75 mm filament diameter used by Bambu Lab A1 and most desktop FDM printers.
pub const DEFAULT_DIAMETER_MM : Double = 1.75

///|
/// Standard 2.85 mm filament diameter used by Ultimaker-class printers.
pub const WIDE_DIAMETER_MM : Double = 2.85

///|
/// Built-in PLA preset (1.24 g/cm^3, 1.75 mm).
pub fn material_pla() -> MaterialSpec {
  {
    name: "PLA",
    kind: PLA,
    density_g_cm3: 1.24,
    diameter_mm: DEFAULT_DIAMETER_MM,
  }
}

///|
/// Built-in PETG preset (1.27 g/cm^3, 1.75 mm).
pub fn material_petg() -> MaterialSpec {
  {
    name: "PETG",
    kind: PETG,
    density_g_cm3: 1.27,
    diameter_mm: DEFAULT_DIAMETER_MM,
  }
}

///|
/// Built-in ABS preset (1.04 g/cm^3, 1.75 mm).
pub fn material_abs() -> MaterialSpec {
  {
    name: "ABS",
    kind: ABS,
    density_g_cm3: 1.04,
    diameter_mm: DEFAULT_DIAMETER_MM,
  }
}

///|
/// Built-in TPU preset (1.21 g/cm^3, 1.75 mm).
pub fn material_tpu() -> MaterialSpec {
  {
    name: "TPU",
    kind: TPU,
    density_g_cm3: 1.21,
    diameter_mm: DEFAULT_DIAMETER_MM,
  }
}

///|
/// Built-in PLA-CF (carbon-fiber reinforced PLA) preset (1.29 g/cm^3, 1.75 mm).
pub fn material_pla_cf() -> MaterialSpec {
  {
    name: "PLA-CF",
    kind: PLACF,
    density_g_cm3: 1.29,
    diameter_mm: DEFAULT_DIAMETER_MM,
  }
}

///|
/// Built-in PETG-HF (high-flow PETG) preset (1.28 g/cm^3, 1.75 mm).
pub fn material_petg_hf() -> MaterialSpec {
  {
    name: "PETG-HF",
    kind: PETGHF,
    density_g_cm3: 1.28,
    diameter_mm: DEFAULT_DIAMETER_MM,
  }
}

///|
/// Built-in ASA preset (1.07 g/cm^3, 1.75 mm).
pub fn material_asa() -> MaterialSpec {
  {
    name: "ASA",
    kind: ASA,
    density_g_cm3: 1.07,
    diameter_mm: DEFAULT_DIAMETER_MM,
  }
}

///|
/// Return the four core built-in 1.75 mm material presets (PLA, PETG, ABS, TPU).
pub fn builtin_materials() -> Array[MaterialSpec] {
  [material_pla(), material_petg(), material_abs(), material_tpu()]
}

///|
/// Return all built-in 1.75 mm material presets including engineering filaments.
pub fn all_materials() -> Array[MaterialSpec] {
  [
    material_pla(),
    material_petg(),
    material_abs(),
    material_tpu(),
    material_pla_cf(),
    material_petg_hf(),
    material_asa(),
  ]
}

///|
fn to_ascii_upper(text : String) -> String {
  let buf = StringBuilder()
  for ch in text {
    let code = ch.to_int()
    if code >= 97 && code <= 122 {
      buf.write_char(Int32::unsafe_to_char(code - 32))
    } else {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
/// Look up a built-in material preset by name (case-insensitive).
pub fn material_by_name(name : String) -> Result[MaterialSpec, CalcError] {
  let key = to_ascii_upper(name.trim().to_owned())
  if key == "PLA" {
    Ok(material_pla())
  } else if key == "PETG" {
    Ok(material_petg())
  } else if key == "ABS" {
    Ok(material_abs())
  } else if key == "TPU" {
    Ok(material_tpu())
  } else if key == "PLA-CF" || key == "PLACF" {
    Ok(material_pla_cf())
  } else if key == "PETG-HF" || key == "PETGHF" {
    Ok(material_petg_hf())
  } else if key == "ASA" {
    Ok(material_asa())
  } else {
    Err(UnknownMaterial(name))
  }
}

///|
/// Create a validated custom material specification.
pub fn material_custom(
  name : String,
  density_g_cm3 : Double,
  diameter_mm~ : Double = DEFAULT_DIAMETER_MM,
) -> Result[MaterialSpec, CalcError] {
  if !is_positive_finite(density_g_cm3) {
    return Err(InvalidDensity(density_g_cm3))
  }
  if !is_positive_finite(diameter_mm) {
    return Err(InvalidDiameter(diameter_mm))
  }
  let clean_name = name.trim().to_owned()
  let final_name = if clean_name.length() == 0 { "Custom" } else { clean_name }
  Ok({ name: final_name, kind: Custom(final_name), density_g_cm3, diameter_mm, })
}

///|
/// Bambu Lab reusable plastic spool (250 g empty, 1000 g nominal filament).
pub fn spool_bambu_reusable() -> SpoolPreset {
  {
    name: "Bambu Reusable Spool",
    tare_weight_g: 250.0,
    nominal_net_weight_g: 1000.0,
  }
}

///|
/// Typical third-party cardboard spool (180 g empty, 1000 g nominal filament).
pub fn spool_cardboard() -> SpoolPreset {
  {
    name: "Cardboard Spool",
    tare_weight_g: 180.0,
    nominal_net_weight_g: 1000.0,
  }
}

///|
/// Typical generic plastic spool (220 g empty, 1000 g nominal filament).
pub fn spool_generic_plastic() -> SpoolPreset {
  {
    name: "Generic Plastic Spool",
    tare_weight_g: 220.0,
    nominal_net_weight_g: 1000.0,
  }
}

///|
/// Bambu Lab A1 preset for rapid prototyping workflows.
pub fn printer_bambu_a1() -> PrinterPreset {
  {
    name: "Bambu Lab A1",
    filament_diameter_mm: DEFAULT_DIAMETER_MM,
    default_margin_ratio: 0.10,
    purge_waste_g: 0.0,
    default_spool: spool_bambu_reusable(),
  }
}

///|
/// Reference mouse-shell prototyping scenario on a Bambu Lab A1:
/// PLA, 650 g gross spool (250 g empty spool -> 400 g remaining),
/// 38 g sliced model, 69 CNY/kg, 10% support/waste margin.
pub fn EstimateInput::bambu_a1_demo() -> EstimateInput {
  let printer = printer_bambu_a1()
  {
    material: material_pla().with_diameter(printer.filament_diameter_mm),
    gross_weight_g: 650.0,
    tare_weight_g: printer.default_spool.tare_weight_g,
    model_weight_g: 38.0,
    price_per_kg: 69.0,
    margin_ratio: printer.default_margin_ratio,
    extra_waste_per_print_g: printer.purge_waste_g,
  }
}
