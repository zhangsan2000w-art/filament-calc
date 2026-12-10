///|
/// Compare how many mouse-shell prototypes can be printed from the same 400 g
/// net filament mass across all built-in materials.
pub fn compare_materials_for_shell(
  net_weight_g : Double,
  model_weight_g : Double,
  price_per_kg : Double,
) -> Array[(String, Int32, Double)] {
  let rows : Array[(String, Int32, Double)] = []
  for mat in @fc.builtin_materials() {
    match
      @fc.estimate_from_net(
        mat,
        net_weight_g,
        model_weight_g,
        price_per_kg,
        margin_ratio=0.10,
      ) {
      Ok(est) =>
        rows.push(
          (est.material_name, est.max_printable_count, est.remaining_length_m),
        )
      Err(_) => ()
    }
  }
  rows
}

///|
/// Decide whether the current Bambu Lab A1 spool can complete one more prototype
/// iteration before ordering a replacement spool.
pub fn can_finish_next_iteration(
  gross_weight_g : Double,
  model_weight_g : Double,
) -> Result[Bool, @fc.CalcError] {
  let printer = @fc.printer_bambu_a1()
  let net = match
    @fc.net_weight_from_spool(
      gross_weight_g,
      printer.default_spool.tare_weight_g,
    ) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  @fc.can_print_count(net, model_weight_g, printer.default_margin_ratio, 1)
}

///|
/// Plan a complete multi-part mouse-shell assembly (top shell + bottom shell + wheel bracket)
/// using Bambu PLA-CF on a weighed spool.
pub fn plan_mouse_assembly_pla_cf(
  gross_weight_g : Double,
  price_per_kg : Double,
) -> Result[@fc.IterationPlan, @fc.CalcError] {
  let printer = @fc.printer_bambu_a1()
  let parts : Array[@fc.IterationPart] = [
    { label: "Top Shell", weight_g: 22.0, },
    { label: "Bottom Shell", weight_g: 16.0, },
    { label: "Wheel Bracket", weight_g: 4.0, },
  ]
  @fc.plan_iterations(
    @fc.material_pla_cf(),
    parts,
    gross_weight_g,
    printer.default_spool.tare_weight_g,
    price_per_kg,
    margin_ratio=printer.default_margin_ratio,
  )
}
