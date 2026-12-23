import Lean

def main : IO Unit := do
  let input ← (← IO.getStdin).getLine
  let report ← IO.ofExcept (Lean.Json.parse input)
  let rows ← IO.ofExcept (report.getObjVal? "rows")
  IO.println rows.compress
