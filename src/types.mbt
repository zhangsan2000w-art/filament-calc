///|
/// Built-in and custom 3D-printing filament material categories.
#derive(Eq, Debug)
pub(all) enum MaterialKind {
  PLA
  PETG
  ABS
  TPU
  PLACF
  PETGHF
  ASA
  Custom(String)
}

///|
/// Physical specification of a filament material.
#derive(Eq, Debug)
pub(all) struct MaterialSpec {
  name : String
  kind : MaterialKind
  density_g_cm3 : Double
  diameter_mm : Double
}

///|
/// Reusable empty-spool specification for deducting spool tare weight.
#derive(Eq, Debug)
pub(all) struct SpoolPreset {
  name : String
  tare_weight_g : Double
  nominal_net_weight_g : Double
}

///|
/// Printer defaults tailored to a real prototyping workflow (e.g., Bambu Lab A1).
#derive(Eq, Debug)
pub(all) struct PrinterPreset {
  name : String
  filament_diameter_mm : Double
  default_margin_ratio : Double
  purge_waste_g : Double
  default_spool : SpoolPreset
}

///|
/// Complete input parameters for estimating remaining filament, cost, and printable count.
#derive(Eq, Debug)
pub(all) struct EstimateInput {
  material : MaterialSpec
  gross_weight_g : Double
  tare_weight_g : Double
  model_weight_g : Double
  price_per_kg : Double
  margin_ratio : Double
  extra_waste_per_print_g : Double
}

///|
/// Computed estimate for a single spool and sliced model.
#derive(Eq, Debug)
pub(all) struct PrintEstimate {
  material_name : String
  diameter_mm : Double
  density_g_cm3 : Double
  grams_per_meter : Double
  gross_weight_g : Double
  tare_weight_g : Double
  net_weight_g : Double
  remaining_length_m : Double
  model_weight_g : Double
  effective_model_weight_g : Double
  price_per_kg : Double
  unit_cost : Double
  effective_unit_cost : Double
  margin_ratio : Double
  extra_waste_per_print_g : Double
  max_printable_count : Int32
  can_print : Bool
  shortage_for_one_g : Double
  leftover_after_max_g : Double
  full_spool_count : Int32
}

///|
/// Batch production / multi-iteration prototyping plan for printing `count` parts.
#derive(Eq, Debug)
pub(all) struct BatchPlan {
  material_name : String
  count : Int32
  total_raw_weight_g : Double
  total_effective_weight_g : Double
  total_effective_length_m : Double
  total_raw_cost : Double
  total_effective_cost : Double
  spools_needed : Int32
}

///|
/// A single sliced component inside a multi-part prototyping iteration.
#derive(Eq, Debug)
pub(all) struct IterationPart {
  label : String
  weight_g : Double
}

///|
/// Combined filament, cost, and spool-sufficiency plan for a multi-part iteration.
#derive(Eq, Debug)
pub(all) struct IterationPlan {
  material_name : String
  part_count : Int32
  parts : Array[IterationPart]
  gross_weight_g : Double
  tare_weight_g : Double
  net_weight_g : Double
  total_raw_weight_g : Double
  total_effective_weight_g : Double
  total_effective_length_m : Double
  total_raw_cost : Double
  total_effective_cost : Double
  margin_ratio : Double
  extra_waste_per_part_g : Double
  enough_filament : Bool
  remaining_after_weight_g : Double
  remaining_after_length_m : Double
  shortage_weight_g : Double
  spools_needed : Int32
}

///|
/// Domain validation errors returned by FilamentCalc functions.
#derive(Eq, Debug)
pub(all) enum CalcError {
  InvalidDensity(Double)
  InvalidDiameter(Double)
  NegativeWeight(String, Double)
  NegativePrice(Double)
  InvalidMargin(Double)
  NonPositiveModelWeight(Double)
  EmptySpoolExceedsGross(Double, Double)
  NonPositiveCount(Int32)
  InvalidSpoolCapacity(Double)
  EmptyPartsList
  UnknownMaterial(String)
}

///|
/// Return a copy of `MaterialSpec` with an overridden filament diameter (mm).
pub fn MaterialSpec::with_diameter(
  self : MaterialSpec,
  diameter_mm : Double,
) -> MaterialSpec {
  {
    name: self.name,
    kind: self.kind,
    density_g_cm3: self.density_g_cm3,
    diameter_mm,
  }
}

///|
/// Construct an `EstimateInput` with sensible defaults for prototyping.
pub fn EstimateInput::new(
  material : MaterialSpec,
  gross_weight_g : Double,
  model_weight_g : Double,
  price_per_kg : Double,
  tare_weight_g~ : Double = 250.0,
  margin_ratio~ : Double = 0.10,
  extra_waste_per_print_g~ : Double = 0.0,
) -> EstimateInput {
  {
    material,
    gross_weight_g,
    tare_weight_g,
    model_weight_g,
    price_per_kg,
    margin_ratio,
    extra_waste_per_print_g,
  }
}
