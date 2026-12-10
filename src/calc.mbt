///|
/// Mathematical constant pi.
pub const PI : Double = 3.141592653589793

///|
fn is_finite(value : Double) -> Bool {
  let diff = value - value
  diff == 0.0
}

///|
fn is_positive_finite(value : Double) -> Bool {
  is_finite(value) && value > 0.0
}

///|
fn is_non_negative_finite(value : Double) -> Bool {
  is_finite(value) && value >= 0.0
}

///|
fn validate_material(material : MaterialSpec) -> Result[Unit, CalcError] {
  if !is_positive_finite(material.density_g_cm3) {
    return Err(InvalidDensity(material.density_g_cm3))
  }
  if !is_positive_finite(material.diameter_mm) {
    return Err(InvalidDiameter(material.diameter_mm))
  }
  Ok(())
}

///|
/// Filament cross-sectional area in square millimeters: pi * (diameter_mm / 2)^2.
pub fn cross_section_mm2(diameter_mm : Double) -> Result[Double, CalcError] {
  if !is_positive_finite(diameter_mm) {
    return Err(InvalidDiameter(diameter_mm))
  }
  let radius_mm = diameter_mm / 2.0
  Ok(PI * radius_mm * radius_mm)
}

///|
/// Filament cross-sectional area in square centimeters: pi * ((diameter_mm / 10) / 2)^2.
pub fn cross_section_cm2(diameter_mm : Double) -> Result[Double, CalcError] {
  match cross_section_mm2(diameter_mm) {
    Ok(area_mm2) => Ok(area_mm2 / 100.0)
    Err(err) => Err(err)
  }
}

///|
/// Linear mass density in grams per meter (g/m) for a given material and diameter.
/// Since 1 m = 100 cm, mass_per_meter = density_g_cm3 * cross_section_cm2 * 100.
pub fn grams_per_meter(material : MaterialSpec) -> Result[Double, CalcError] {
  match validate_material(material) {
    Err(err) => return Err(err)
    Ok(_) => ()
  }
  match cross_section_cm2(material.diameter_mm) {
    Ok(area_cm2) => Ok(material.density_g_cm3 * area_cm2 * 100.0)
    Err(err) => Err(err)
  }
}

///|
/// Approximate filament length (meters) contained in a 1 kg (1000 g) spool.
pub fn length_per_kg_m(material : MaterialSpec) -> Result[Double, CalcError] {
  weight_to_length_m(1000.0, material)
}

///|
/// Convert filament net weight (grams) into length (meters).
pub fn weight_to_length_m(
  weight_g : Double,
  material : MaterialSpec,
) -> Result[Double, CalcError] {
  if !is_non_negative_finite(weight_g) {
    return Err(NegativeWeight("weight_g", weight_g))
  }
  match grams_per_meter(material) {
    Ok(gpm) => Ok(weight_g / gpm)
    Err(err) => Err(err)
  }
}

///|
/// Convert filament length (meters) into net weight (grams).
pub fn length_to_weight_g(
  length_m : Double,
  material : MaterialSpec,
) -> Result[Double, CalcError] {
  if !is_non_negative_finite(length_m) {
    return Err(NegativeWeight("length_m", length_m))
  }
  match grams_per_meter(material) {
    Ok(gpm) => Ok(length_m * gpm)
    Err(err) => Err(err)
  }
}

///|
/// Deduct empty spool tare weight from total weighed spool mass.
/// Returns `Err(EmptySpoolExceedsGross)` when gross weight is smaller than tare weight.
pub fn net_weight_from_spool(
  gross_weight_g : Double,
  tare_weight_g : Double,
) -> Result[Double, CalcError] {
  if !is_non_negative_finite(gross_weight_g) {
    return Err(NegativeWeight("gross_weight_g", gross_weight_g))
  }
  if !is_non_negative_finite(tare_weight_g) {
    return Err(NegativeWeight("tare_weight_g", tare_weight_g))
  }
  if gross_weight_g < tare_weight_g {
    return Err(EmptySpoolExceedsGross(gross_weight_g, tare_weight_g))
  }
  Ok(gross_weight_g - tare_weight_g)
}

///|
/// Deduct empty spool tare weight and clamp sub-tare readings to 0 g.
pub fn net_weight_from_spool_clamped(
  gross_weight_g : Double,
  tare_weight_g : Double,
) -> Result[Double, CalcError] {
  if !is_non_negative_finite(gross_weight_g) {
    return Err(NegativeWeight("gross_weight_g", gross_weight_g))
  }
  if !is_non_negative_finite(tare_weight_g) {
    return Err(NegativeWeight("tare_weight_g", tare_weight_g))
  }
  let net = gross_weight_g - tare_weight_g
  if net < 0.0 {
    Ok(0.0)
  } else {
    Ok(net)
  }
}

///|
/// Effective filament consumed per part after applying support/waste margin and fixed purge waste.
/// Formula: model_weight_g * (1 + margin_ratio) + extra_waste_g.
pub fn effective_weight_g(
  model_weight_g : Double,
  margin_ratio : Double,
  extra_waste_g~ : Double = 0.0,
) -> Result[Double, CalcError] {
  if !is_positive_finite(model_weight_g) {
    return Err(NonPositiveModelWeight(model_weight_g))
  }
  if !is_non_negative_finite(margin_ratio) {
    return Err(InvalidMargin(margin_ratio))
  }
  if !is_non_negative_finite(extra_waste_g) {
    return Err(NegativeWeight("extra_waste_g", extra_waste_g))
  }
  Ok(model_weight_g * (1.0 + margin_ratio) + extra_waste_g)
}

///|
/// Compute filament cost for a given mass (grams) and price per kilogram.
/// Formula: weight_g / 1000.0 * price_per_kg.
pub fn unit_cost(
  weight_g : Double,
  price_per_kg : Double,
) -> Result[Double, CalcError] {
  if !is_non_negative_finite(weight_g) {
    return Err(NegativeWeight("weight_g", weight_g))
  }
  if !is_non_negative_finite(price_per_kg) {
    return Err(NegativePrice(price_per_kg))
  }
  Ok(weight_g / 1000.0 * price_per_kg)
}

///|
fn floor_non_negative_ratio(numerator : Double, denominator : Double) -> Int32 {
  // Guard tiny floating-point rounding drift such as 3.9999999999999996 when
  // an exact multiple (e.g., 4 * 41.8 = 167.2) is divided back by 41.8.
  let raw = numerator / denominator
  let floored = raw.to_int()
  let next_int = floored + 1
  if (next_int.to_double() - raw).abs() <= 1.0e-12 {
    next_int
  } else {
    floored
  }
}

///|
/// Conservative count of full parts printable from `remaining_weight_g` (floored).
pub fn max_printable_count(
  remaining_weight_g : Double,
  model_weight_g : Double,
  margin_ratio : Double,
  extra_waste_g~ : Double = 0.0,
) -> Result[Int32, CalcError] {
  if !is_non_negative_finite(remaining_weight_g) {
    return Err(NegativeWeight("remaining_weight_g", remaining_weight_g))
  }
  let eff = match
    effective_weight_g(model_weight_g, margin_ratio, extra_waste_g~) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  if remaining_weight_g == 0.0 {
    return Ok(0)
  }
  Ok(floor_non_negative_ratio(remaining_weight_g, eff))
}

///|
/// Check whether the remaining filament is enough to print `desired_count` parts.
pub fn can_print_count(
  remaining_weight_g : Double,
  model_weight_g : Double,
  margin_ratio : Double,
  desired_count : Int32,
  extra_waste_g~ : Double = 0.0,
) -> Result[Bool, CalcError] {
  if desired_count <= 0 {
    return Err(NonPositiveCount(desired_count))
  }
  match
    max_printable_count(
      remaining_weight_g,
      model_weight_g,
      margin_ratio,
      extra_waste_g~,
    ) {
    Ok(count) => Ok(count >= desired_count)
    Err(err) => Err(err)
  }
}

///|
/// Perform a complete filament estimate from weighed spool gross mass and tare mass.
pub fn estimate(input : EstimateInput) -> Result[PrintEstimate, CalcError] {
  let gpm = match grams_per_meter(input.material) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let net_g = match
    net_weight_from_spool(input.gross_weight_g, input.tare_weight_g) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let eff_g = match
    effective_weight_g(
      input.model_weight_g,
      input.margin_ratio,
      extra_waste_g=input.extra_waste_per_print_g,
    ) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let raw_cost = match unit_cost(input.model_weight_g, input.price_per_kg) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let eff_cost = match unit_cost(eff_g, input.price_per_kg) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let remaining_m = net_g / gpm
  let max_count = if net_g == 0.0 {
    0
  } else {
    floor_non_negative_ratio(net_g, eff_g)
  }
  let can_print = max_count >= 1
  let shortage = if can_print { 0.0 } else { eff_g - net_g }
  let raw_leftover = net_g - max_count.to_double() * eff_g
  let leftover = if raw_leftover < 1.0e-12 { 0.0 } else { raw_leftover }
  let full_spool_count = floor_non_negative_ratio(1000.0, eff_g)
  Ok({
    material_name: input.material.name,
    diameter_mm: input.material.diameter_mm,
    density_g_cm3: input.material.density_g_cm3,
    grams_per_meter: gpm,
    gross_weight_g: input.gross_weight_g,
    tare_weight_g: input.tare_weight_g,
    net_weight_g: net_g,
    remaining_length_m: remaining_m,
    model_weight_g: input.model_weight_g,
    effective_model_weight_g: eff_g,
    price_per_kg: input.price_per_kg,
    unit_cost: raw_cost,
    effective_unit_cost: eff_cost,
    margin_ratio: input.margin_ratio,
    extra_waste_per_print_g: input.extra_waste_per_print_g,
    max_printable_count: max_count,
    can_print,
    shortage_for_one_g: shortage,
    leftover_after_max_g: leftover,
    full_spool_count,
  })
}

///|
/// Convenience helper when the net remaining filament mass (g) is already known
/// (sets `gross_weight_g = net_weight_g` and `tare_weight_g = 0.0`).
pub fn estimate_from_net(
  material : MaterialSpec,
  net_weight_g : Double,
  model_weight_g : Double,
  price_per_kg : Double,
  margin_ratio~ : Double = 0.10,
  extra_waste_per_print_g~ : Double = 0.0,
) -> Result[PrintEstimate, CalcError] {
  estimate({
    material,
    gross_weight_g: net_weight_g,
    tare_weight_g: 0.0,
    model_weight_g,
    price_per_kg,
    margin_ratio,
    extra_waste_per_print_g,
  })
}

///|
/// Plan total filament mass, length, cost, and spool count needed for `count` parts.
pub fn plan_batch(
  material : MaterialSpec,
  model_weight_g : Double,
  count : Int32,
  price_per_kg : Double,
  margin_ratio~ : Double = 0.10,
  extra_waste_per_print_g~ : Double = 0.0,
  spool_net_weight_g~ : Double = 1000.0,
) -> Result[BatchPlan, CalcError] {
  if count <= 0 {
    return Err(NonPositiveCount(count))
  }
  if !is_positive_finite(spool_net_weight_g) {
    return Err(InvalidSpoolCapacity(spool_net_weight_g))
  }
  let eff_single = match
    effective_weight_g(
      model_weight_g,
      margin_ratio,
      extra_waste_g=extra_waste_per_print_g,
    ) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let total_raw_weight_g = model_weight_g * count.to_double()
  let total_effective_weight_g = eff_single * count.to_double()
  let total_effective_length_m = match
    weight_to_length_m(total_effective_weight_g, material) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let total_raw_cost = match unit_cost(total_raw_weight_g, price_per_kg) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let total_effective_cost = match
    unit_cost(total_effective_weight_g, price_per_kg) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let exact_spools = total_effective_weight_g / spool_net_weight_g
  let floor_spools = exact_spools.to_int()
  let spools_needed = if (exact_spools - floor_spools.to_double()).abs() <=
    1.0e-12 {
    floor_spools
  } else {
    floor_spools + 1
  }
  Ok({
    material_name: material.name,
    count,
    total_raw_weight_g,
    total_effective_weight_g,
    total_effective_length_m,
    total_raw_cost,
    total_effective_cost,
    spools_needed,
  })
}

///|
fn ceil_spools(total_weight_g : Double, spool_net_weight_g : Double) -> Int32 {
  let exact_spools = total_weight_g / spool_net_weight_g
  let floor_spools = exact_spools.to_int()
  if (exact_spools - floor_spools.to_double()).abs() <= 1.0e-12 {
    floor_spools
  } else {
    floor_spools + 1
  }
}

///|
/// Plan a multi-part prototyping iteration (e.g. mouse top shell + bottom shell + wheel bracket)
/// against a weighed spool, computing total mass, length, cost, sufficiency, and leftover filament.
pub fn plan_iterations(
  material : MaterialSpec,
  parts : Array[IterationPart],
  gross_weight_g : Double,
  tare_weight_g : Double,
  price_per_kg : Double,
  margin_ratio~ : Double = 0.10,
  extra_waste_per_part_g~ : Double = 0.0,
  spool_net_weight_g~ : Double = 1000.0,
) -> Result[IterationPlan, CalcError] {
  if parts.length() == 0 {
    return Err(EmptyPartsList)
  }
  if !is_positive_finite(spool_net_weight_g) {
    return Err(InvalidSpoolCapacity(spool_net_weight_g))
  }
  if !is_non_negative_finite(margin_ratio) {
    return Err(InvalidMargin(margin_ratio))
  }
  if !is_non_negative_finite(extra_waste_per_part_g) {
    return Err(NegativeWeight("extra_waste_per_part_g", extra_waste_per_part_g))
  }
  let gpm = match grams_per_meter(material) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let net_weight_g = match
    net_weight_from_spool(gross_weight_g, tare_weight_g) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let mut total_raw_weight_g = 0.0
  let mut total_effective_weight_g = 0.0
  for part in parts {
    let eff = match
      effective_weight_g(
        part.weight_g,
        margin_ratio,
        extra_waste_g=extra_waste_per_part_g,
      ) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    total_raw_weight_g = total_raw_weight_g + part.weight_g
    total_effective_weight_g = total_effective_weight_g + eff
  }
  let total_effective_length_m = total_effective_weight_g / gpm
  let total_raw_cost = match unit_cost(total_raw_weight_g, price_per_kg) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let total_effective_cost = match
    unit_cost(total_effective_weight_g, price_per_kg) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let enough_filament = net_weight_g + 1.0e-12 >= total_effective_weight_g
  let remaining_after_weight_g = if enough_filament {
    let diff = net_weight_g - total_effective_weight_g
    if diff < 1.0e-12 {
      0.0
    } else {
      diff
    }
  } else {
    0.0
  }
  let remaining_after_length_m = remaining_after_weight_g / gpm
  let shortage_weight_g = if enough_filament {
    0.0
  } else {
    total_effective_weight_g - net_weight_g
  }
  let spools_needed = ceil_spools(total_effective_weight_g, spool_net_weight_g)
  Ok({
    material_name: material.name,
    part_count: parts.length(),
    parts,
    gross_weight_g,
    tare_weight_g,
    net_weight_g,
    total_raw_weight_g,
    total_effective_weight_g,
    total_effective_length_m,
    total_raw_cost,
    total_effective_cost,
    margin_ratio,
    extra_waste_per_part_g,
    enough_filament,
    remaining_after_weight_g,
    remaining_after_length_m,
    shortage_weight_g,
    spools_needed,
  })
}
