///|
/// Whether the spool can complete the job and has enough for a repeat.
#derive(Eq, Debug)
pub(all) enum FilamentStatus {
  Insufficient
  Tight
  Sufficient
}

///|
pub fn PrintEstimate::filament_status(self : PrintEstimate) -> FilamentStatus {
  if !self.can_print {
    Insufficient
  } else if self.max_printable_count == 1 {
    Tight
  } else {
    Sufficient
  }
}

///|
pub fn IterationPlan::filament_status(self : IterationPlan) -> FilamentStatus {
  if !self.enough_filament {
    Insufficient
  } else if self.remaining_after_weight_g + 1.0e-12 <
    self.total_effective_weight_g {
    Tight
  } else {
    Sufficient
  }
}

///|
/// Remaining mass as a percentage of a standard 1 kg spool.
/// `gauge_percent` caps the display arc at one full turn for larger spools.
#derive(Eq, Debug)
pub(all) struct SpoolFill {
  percent : Double
  gauge_percent : Double
}

///|
pub fn spool_fill(net_weight_g : Double) -> SpoolFill {
  let capacity_g = spool_bambu_reusable().nominal_net_weight_g
  let percent = net_weight_g / (capacity_g / 100.0)
  { percent, gauge_percent: percent.clamp(min=0.0, max=100.0), }
}

///|
/// An effective part weight and its share of the spool or required mass.
#derive(Eq, Debug)
pub(all) struct IterationPartShare {
  label : String
  effective_weight_g : Double
  percent : Double
}

///|
#derive(Eq, Debug)
pub(all) struct IterationBreakdown {
  parts : Array[IterationPartShare]
  remaining_percent : Double
}

///|
/// Shares use the starting net mass when the job fits, or the total required
/// mass when the job is short, so every required part remains visible.
pub fn IterationPlan::breakdown(
  self : IterationPlan,
) -> Result[IterationBreakdown, CalcError] {
  let basis_g = self.net_weight_g.max(self.total_effective_weight_g)
  let parts : Array[IterationPartShare] = []
  for part in self.parts {
    let effective_weight_g = match
      effective_weight_g(
        part.weight_g,
        self.margin_ratio,
        extra_waste_g=self.extra_waste_per_part_g,
      ) {
      Ok(weight) => weight
      Err(err) => return Err(err)
    }
    parts.push({
      label: part.label,
      effective_weight_g,
      percent: effective_weight_g / basis_g * 100.0,
    })
  }
  Ok({
    parts,
    remaining_percent: self.remaining_after_weight_g / basis_g * 100.0,
  })
}

///|
/// Length of a 1 kg spool and the percentage relative to the longest preset.
#derive(Eq, Debug)
pub(all) struct MaterialLength {
  name : String
  length_m : Double
  percent_of_longest : Double
}

///|
pub fn compare_material_lengths() -> Result[Array[MaterialLength], CalcError] {
  let lengths : Array[(String, Double)] = []
  let mut longest_m = 0.0
  for material in all_materials() {
    let length_m = match length_per_kg_m(material) {
      Ok(length) => length
      Err(err) => return Err(err)
    }
    lengths.push((material.name, length_m))
    longest_m = longest_m.max(length_m)
  }
  Ok(
    lengths.map(fn(entry) {
      let (name, length_m) = entry
      { name, length_m, percent_of_longest: length_m / longest_m * 100.0, }
    }),
  )
}
